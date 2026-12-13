using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEditor.Build;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;
using RunCyra.EditorTools;

public static class WorldBootstrapMenu
{
    private const string Root = "Assets/Scenes";
    private const string MaterialRoot = "Assets/GeneratedWorldMaterials";

    private const string MainMapScene = Root + "/MainMapScene.unity";
    private const string StadiumScene = Root + "/StadiumScene.unity";
    private const string LabOverlayScene = Root + "/LabOverlay.unity";
    private const string ShopOverlayScene = Root + "/ShopOverlay.unity";
    private const string MuseumOverlayScene = Root + "/MuseumOverlay.unity";

    private sealed class Theme
    {
        public Material Grass;
        public Material Road;
        public Material Concrete;
        public Material Stone;
        public Material DarkStone;
        public Material Roof;
        public Material Glass;
        public Material Water;
        public Material Track;
        public Material Field;
        public Material AccentBlue;
        public Material AccentRed;
        public Material AccentGold;
        public Material Metal;
        public Material White;
        public Material Wood;
    }

    [MenuItem("Athletics/Rebuild Procedural MainMapScene")]
    public static void RebuildProceduralMainMapScene()
    {
        Directory.CreateDirectory(Root);
        Directory.CreateDirectory(MaterialRoot);
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        foreach (var path in AssetDatabase.GetAllAssetPaths())
        {
            if (path.IndexOf("Resources/Textures/Athlete", System.StringComparison.OrdinalIgnoreCase) >= 0 &&
                path.EndsWith("_Normal.png", System.StringComparison.OrdinalIgnoreCase))
            {
                AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceUpdate);
            }
        }
        CreateMainMapScene(BuildTheme());
        MasterPhotorealismEnforcer.ApplyMasterPhotorealism();
        RunCyra.Editor.SkySetupTool.Setup();
        RunCyra.Editor.RealismSetupTool.Setup();
        EditorSceneManager.OpenScene(MainMapScene, OpenSceneMode.Single);
        EditorSceneManager.SaveScene(EditorSceneManager.GetActiveScene(), MainMapScene);
        AssetDatabase.SaveAssets();
        Debug.Log("[WorldBootstrap] Rebuilt procedural MainMapScene.");
    }

    [MenuItem("Athletics/Bootstrap World")]
    public static void BootstrapWorld()
    {
        // Self-heal first: an earlier photorealism pass re-saved StadiumScene
        // WITHOUT the procedural stadium (the enforcer only adds lighting), which
        // left the race scene empty. Regenerate any scene whose world root is
        // missing before applying the look pass on top.
        EnsureProceduralScenes();
        MasterPhotorealismEnforcer.ApplyMasterPhotorealism();
    }

    private static void EnsureProceduralScenes()
    {
        Directory.CreateDirectory(Root);
        Directory.CreateDirectory(MaterialRoot);

        EditorSceneManager.OpenScene(StadiumScene, OpenSceneMode.Single);
        if (GameObject.Find("StadiumRoot") == null)
        {
            Debug.LogWarning("[WorldBootstrap] StadiumScene has no StadiumRoot — regenerating the procedural stadium scene");
            CreateStadiumScene(BuildTheme());
        }

        EditorSceneManager.OpenScene(MainMapScene, OpenSceneMode.Single);
        if (GameObject.Find("WorldRoot") == null)
        {
            Debug.LogWarning("[WorldBootstrap] MainMapScene has no WorldRoot — regenerating the procedural campus scene");
            CreateMainMapScene(BuildTheme());
        }
    }

    [MenuItem("Athletics/Repair Build Scenes")]
    public static void RepairBuildScenes()
    {
        EnsureBuildSettings();
        AssetDatabase.SaveAssets();
        EditorUtility.DisplayDialog(
            "Athletics World",
            "Build scenes were repaired and MainMapScene is now first.",
            "OK"
        );
    }

    private static void EnsureBuildSettings()
    {
        EditorBuildSettings.scenes = new[]
        {
            new EditorBuildSettingsScene(MainMapScene, true),
            new EditorBuildSettingsScene(StadiumScene, true),
            new EditorBuildSettingsScene(LabOverlayScene, true),
            new EditorBuildSettingsScene(ShopOverlayScene, true),
            new EditorBuildSettingsScene(MuseumOverlayScene, true)
        };
    }

    private static Theme BuildTheme()
    {
        return new Theme
        {
            Grass = EnsureMaterial("Grass", new Color(0.30f, 0.56f, 0.28f), 0.0f, 0.12f),
            Road = EnsureMaterial("Road", new Color(0.12f, 0.14f, 0.18f), 0.0f, 0.14f),
            Concrete = EnsureMaterial("Concrete", new Color(0.68f, 0.70f, 0.74f), 0.0f, 0.22f),
            Stone = EnsureMaterial("Stone", new Color(0.77f, 0.77f, 0.78f), 0.0f, 0.24f),
            DarkStone = EnsureMaterial("DarkStone", new Color(0.18f, 0.20f, 0.24f), 0.0f, 0.18f),
            Roof = EnsureMaterial("Roof", new Color(0.14f, 0.16f, 0.24f), 0.0f, 0.36f),
            Glass = EnsureMaterial("Glass", new Color(0.38f, 0.72f, 0.86f), 0.0f, 0.52f),
            Water = EnsureMaterial("Water", new Color(0.11f, 0.39f, 0.62f), 0.0f, 0.58f),
            Track = EnsureMaterial("Track", new Color(0.73f, 0.18f, 0.18f), 0.0f, 0.08f),
            Field = EnsureMaterial("Field", new Color(0.16f, 0.42f, 0.18f), 0.0f, 0.11f),
            AccentBlue = EnsureMaterial("AccentBlue", new Color(0.18f, 0.55f, 0.94f), 0.0f, 0.40f),
            AccentRed = EnsureMaterial("AccentRed", new Color(0.89f, 0.26f, 0.29f), 0.0f, 0.32f),
            AccentGold = EnsureMaterial("AccentGold", new Color(0.89f, 0.68f, 0.20f), 0.0f, 0.24f),
            Metal = EnsureMaterial("Metal", new Color(0.56f, 0.60f, 0.66f), 0.0f, 0.34f),
            White = EnsureMaterial("White", new Color(0.94f, 0.95f, 0.96f), 0.0f, 0.16f),
            Wood = EnsureMaterial("Wood", new Color(0.43f, 0.27f, 0.16f), 0.0f, 0.14f)
        };
    }

    private static void CreateMainMapScene(Theme theme)
    {
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        scene.name = "MainMapScene";

        var root = new GameObject("WorldRoot").transform;
        var env = new GameObject("Environment").transform;
        env.SetParent(root, false);
        var buildings = new GameObject("Buildings").transform;
        buildings.SetParent(root, false);
        var props = new GameObject("Props").transform;
        props.SetParent(root, false);

        EnsureDirectionalLight();
        var camera = EnsureMainCamera();
        SetupMainMapCamera(camera);

        var bridge = new GameObject("WorldBridge");
        bridge.AddComponent<FlutterUnityBridge>();
        bridge.AddComponent<FlutterUnityIntegration.UnityMessageManager>();
        var main = bridge.AddComponent<MainMapSceneController>();
        main.worldRoot = root;
        main.worldCamera = camera;

        BuildCampusEnvironment(env, theme);
        BuildCampusPaths(env, theme);
        BuildCampusDecorations(props, theme);
        BuildCampusBuildings(buildings, theme);

        BuildSelectionBubbleUi(camera.transform);
        EditorSceneManager.SaveScene(scene, MainMapScene);
    }

    private static void CreateStadiumScene(Theme theme)
    {
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        scene.name = "StadiumScene";

        EnsureDirectionalLight();
        var camera = EnsureMainCamera();
        SetupStadiumCamera(camera);

        var bridge = new GameObject("WorldBridge");
        bridge.AddComponent<FlutterUnityBridge>();
        bridge.AddComponent<FlutterUnityIntegration.UnityMessageManager>();

        var stadiumRoot = new GameObject("StadiumRoot").transform;
        BuildStadiumScene(stadiumRoot, theme);

        var controllerObject = new GameObject("StadiumSceneController");
        var controller = controllerObject.AddComponent<StadiumRaceController>();
        controller.runnerRoot = BuildRunnerFigure(stadiumRoot, theme);
        controller.runDurationSeconds = 10.2f;
        controller.runDistance = 100f;

        EditorSceneManager.SaveScene(scene, StadiumScene);
    }

    private static void CreateOverlayScene(string path, string zoneId, string title, string body, string actionLabel)
    {
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        scene.name = Path.GetFileNameWithoutExtension(path);

        EnsureDirectionalLight();
        EnsureMainCamera();

        var bridge = new GameObject("WorldBridge");
        bridge.AddComponent<FlutterUnityBridge>();
        bridge.AddComponent<FlutterUnityIntegration.UnityMessageManager>();

        var controllerGo = new GameObject("OverlayController");
        var overlayController = controllerGo.AddComponent<WorldOverlayController>();
        overlayController.overlayTitle = title;
        overlayController.zoneId = zoneId;
        overlayController.bodyCopy = body;
        overlayController.actionLabel = actionLabel;

        var canvas = new GameObject("OverlayCanvas");
        var overlayCanvas = canvas.AddComponent<Canvas>();
        overlayCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvas.AddComponent<CanvasScaler>();
        canvas.AddComponent<GraphicRaycaster>();

        var safePanel = CreatePanel(canvas.transform, "SafePanel", new Color(0.04f, 0.08f, 0.14f, 0.96f));
        Stretch(safePanel.GetComponent<RectTransform>(), 0f, 0f, 0f, 0f);

        var backButton = CreateButton(safePanel.transform, "BackButton", "<", new Color(0.12f, 0.18f, 0.28f, 1f));
        Place(backButton.GetComponent<RectTransform>(), 32f, -32f, 72f, 72f);

        var header = CreatePanel(safePanel.transform, "HeaderCard", new Color(0.10f, 0.16f, 0.24f, 0.96f));
        var headerRect = header.GetComponent<RectTransform>();
        headerRect.anchorMin = new Vector2(0.02f, 0.72f);
        headerRect.anchorMax = new Vector2(0.98f, 0.96f);
        headerRect.offsetMin = Vector2.zero;
        headerRect.offsetMax = Vector2.zero;

        var titleText = CreateText(header.transform, "Title", title, 38, TextAnchor.MiddleLeft, Color.white, true);
        var titleRect = titleText.GetComponent<RectTransform>();
        titleRect.anchorMin = new Vector2(0.03f, 0.48f);
        titleRect.anchorMax = new Vector2(0.97f, 0.88f);
        titleRect.offsetMin = Vector2.zero;
        titleRect.offsetMax = Vector2.zero;

        var bodyText = CreateText(header.transform, "Body", body, 20, TextAnchor.MiddleLeft, new Color(0.84f, 0.89f, 0.96f, 0.95f), false);
        var bodyRect = bodyText.GetComponent<RectTransform>();
        bodyRect.anchorMin = new Vector2(0.03f, 0.12f);
        bodyRect.anchorMax = new Vector2(0.97f, 0.50f);
        bodyRect.offsetMin = Vector2.zero;
        bodyRect.offsetMax = Vector2.zero;

        var actionButton = CreateButton(safePanel.transform, "ActionButton", actionLabel, new Color(0.18f, 0.70f, 0.95f, 1f));
        var actionRect = actionButton.GetComponent<RectTransform>();
        actionRect.anchorMin = new Vector2(0.03f, 0.07f);
        actionRect.anchorMax = new Vector2(0.97f, 0.22f);
        actionRect.offsetMin = Vector2.zero;
        actionRect.offsetMax = Vector2.zero;

        overlayController.backButton = backButton;
        overlayController.actionButton = actionButton;
        overlayController.titleText = titleText;
        overlayController.bodyText = bodyText;

        EditorSceneManager.SaveScene(scene, path);
    }

    private static void BuildCampusEnvironment(Transform parent, Theme theme)
    {
        var terrainPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_terrain.fbx")
            ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_campus.fbx");

        if (terrainPrefab != null)
        {
            var terrainInstance = PrefabUtility.InstantiatePrefab(terrainPrefab, parent) as GameObject;
            terrainInstance.name = "Campus_3D_Terrain";
            terrainInstance.transform.localPosition = Vector3.zero;
            terrainInstance.transform.localScale = Vector3.one;
        }
        else
        {
            var ground = CreatePrimitive(parent, PrimitiveType.Plane, "GrassGround", new Vector3(0f, 0f, 0f), new Vector3(18f, 1f, 18f), theme.Grass);
        }
    }

    private static void BuildCampusPaths(Transform parent, Theme theme)
    {
        // Handled directly by 3D campus terrain and roads
    }

    private static void BuildCampusDecorations(Transform parent, Theme theme)
    {
        // 3D Campus props
    }

    private static void BuildCampusBuildings(Transform parent, Theme theme)
    {
        CreateStadiumBuilding(parent, theme, new Vector3(0f, 0f, 0f));
        CreateLaboratoryBuilding(parent, theme, new Vector3(-24f, 0f, -12f));
        CreateShopBuilding(parent, theme, new Vector3(24f, 0f, -12f));
        CreateMuseumBuilding(parent, theme, new Vector3(-24f, 0f, 22f));
    }

    private static void BuildStadiumScene(Transform root, Theme theme)
    {
        StadiumRealismSceneBuilder.BuildRealismStadiumScene();
    }

    private static Transform BuildRunnerFigure(Transform root, Theme theme)
    {
        var runner = new GameObject("Runner");
        runner.transform.SetParent(root, false);
        runner.transform.localPosition = new Vector3(0f, 0.2f, -7.6f);
        runner.transform.localRotation = Quaternion.Euler(0f, 0f, 0f);

        RunCyra.Athlete.AthleteRigBuilder.Build(runner.transform);
        WorldRuntimeEnhancer.ApplyAthleteAppearance(runner.transform, new WorldGameState
        {
            runnerGender = "male",
            runnerBodyType = "sprinter",
            runnerHairStyle = "short",
            runnerSkinToneIndex = 1,
            runnerKitColorValue = unchecked((int)0xFF0EB8D8),
            runnerBibNumber = 101,
            runnerHeightScale = 1f
        });

        return runner.transform;
    }

    private static void BuildSelectionBubbleUi(Transform cameraTransform)
    {
        var canvasGo = new GameObject("WorldSelectionBubbleCanvas");
        var canvas = canvasGo.AddComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceOverlay;
        canvasGo.AddComponent<CanvasScaler>();
        canvasGo.AddComponent<GraphicRaycaster>();

        var bubbleRoot = new GameObject("BubbleRoot");
        bubbleRoot.transform.SetParent(canvasGo.transform, false);
        var rootRect = bubbleRoot.AddComponent<RectTransform>();
        rootRect.anchorMin = new Vector2(0.5f, 0.5f);
        rootRect.anchorMax = new Vector2(0.5f, 0.5f);
        rootRect.sizeDelta = new Vector2(280f, 78f);

        var panel = CreatePanel(bubbleRoot.transform, "BubblePanel", new Color(0.08f, 0.11f, 0.17f, 0.93f));
        Stretch(panel.GetComponent<RectTransform>(), 0f, 0f, 0f, 0f);

        var button = CreateButton(panel.transform, "ActionButton", "Enter", new Color(0.18f, 0.58f, 0.95f, 0.96f));
        var buttonRect = button.GetComponent<RectTransform>();
        buttonRect.anchorMin = new Vector2(0.06f, 0.13f);
        buttonRect.anchorMax = new Vector2(0.94f, 0.87f);
        buttonRect.offsetMin = Vector2.zero;
        buttonRect.offsetMax = Vector2.zero;

        var title = CreateText(button.transform, "Title", "Enter", 22, TextAnchor.MiddleCenter, Color.white, true);
        Stretch(title.GetComponent<RectTransform>(), 0f, 0f, 0f, 0f);

        var bubble = canvasGo.AddComponent<WorldSelectionBubble>();
        bubble.root = rootRect;
        bubble.actionButton = button;
        bubble.titleText = title;
        bubble.worldCamera = cameraTransform.GetComponent<Camera>();
    }

    private static void CreateWaterFeature(Transform parent, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Plane, "Water", new Vector3(-32f, -0.02f, 14f), new Vector3(4.2f, 1f, 2.6f), theme.Water, Quaternion.Euler(0f, 0f, -7f));
        CreatePrimitive(parent, PrimitiveType.Plane, "Water2", new Vector3(-30f, -0.015f, 19f), new Vector3(3.0f, 1f, 1.8f), theme.Water, Quaternion.Euler(0f, 0f, 12f));
    }

    private static void CreateHills(Transform parent, Theme theme)
    {
        CreateHill(parent, new Vector3(-36f, 1.1f, -18f), new Vector3(9f, 2.2f, 7f), theme.DarkStone);
        CreateHill(parent, new Vector3(34f, 0.9f, -20f), new Vector3(8f, 1.8f, 8f), theme.DarkStone);
        CreateHill(parent, new Vector3(-36f, 1.2f, 28f), new Vector3(10f, 2.4f, 8f), theme.DarkStone);
        CreateHill(parent, new Vector3(34f, 1.0f, 30f), new Vector3(9f, 2.0f, 9f), theme.DarkStone);
    }

    private static void CreateCampusTreeLine(Transform parent, Theme theme)
    {
        CreateTreeRow(parent, new Vector3(-28f, 0f, -28f), 8, 6.2f, 4.6f, theme);
        CreateTreeRow(parent, new Vector3(28f, 0f, -28f), 8, 6.2f, 4.6f, theme);
        CreateTreeRow(parent, new Vector3(-30f, 0f, 30f), 9, 6.0f, 4.8f, theme);
        CreateTreeRow(parent, new Vector3(28f, 0f, 30f), 9, 6.0f, 4.8f, theme);
        CreateTreeCluster(parent, new Vector3(-16f, 0f, 6f), 5, theme);
        CreateTreeCluster(parent, new Vector3(15f, 0f, 7f), 5, theme);
        CreateTreeCluster(parent, new Vector3(-13f, 0f, 24f), 4, theme);
        CreateTreeCluster(parent, new Vector3(14f, 0f, 24f), 4, theme);
    }

    private static void CreateCampusLighting(Transform parent, Theme theme)
    {
        CreateLampLine(parent, new Vector3(-26f, 0f, -18f), 6, 8.0f, 0f, theme);
        CreateLampLine(parent, new Vector3(26f, 0f, -18f), 6, 8.0f, 0f, theme);
        CreateLampLine(parent, new Vector3(-26f, 0f, 26f), 6, 8.0f, 0f, theme);
        CreateLampLine(parent, new Vector3(26f, 0f, 26f), 6, 8.0f, 0f, theme);
    }

    private static void CreatePlaza(Transform parent, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Plane, "CentralPlaza", new Vector3(0f, 0.018f, 0f), new Vector3(4.0f, 1f, 4.0f), theme.Concrete);
        CreatePrimitive(parent, PrimitiveType.Cylinder, "PlazaCircle", new Vector3(0f, 0.03f, 0f), new Vector3(2.4f, 0.10f, 2.4f), theme.AccentBlue);
    }

    private static void CreateStadiumBuilding(Transform parent, Theme theme, Vector3 position)
    {
        var root = new GameObject("Stadium");
        root.transform.SetParent(parent, false);
        root.transform.localPosition = position;

        var stadiumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_stadium.fbx")
            ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/TokyoOlympicStadium.fbx")
            ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/IAAF_OlympicTrack.fbx");

        if (stadiumPrefab != null)
        {
            var stadiumInstance = PrefabUtility.InstantiatePrefab(stadiumPrefab, root.transform) as GameObject;
            stadiumInstance.name = "StadiumModel";
            stadiumInstance.transform.localPosition = Vector3.zero;
            stadiumInstance.transform.localScale = Vector3.one * 0.12f;
        }

        var collider = root.AddComponent<BoxCollider>();
        collider.center = new Vector3(0f, 4.5f, 0f);
        collider.size = new Vector3(24f, 10f, 18f);

        var interact = root.AddComponent<WorldBuildingInteractable>();
        interact.zoneId = "stadium";
        interact.displayName = "Stadium";
        interact.bubbleAnchor = CreateAnchor(root.transform, "BubbleAnchor", new Vector3(0f, 11f, 0f));
    }

    private static void CreateLaboratoryBuilding(Transform parent, Theme theme, Vector3 position)
    {
        var root = new GameObject("Laboratory");
        root.transform.SetParent(parent, false);
        root.transform.localPosition = position;

        var labPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_lab.fbx");
        if (labPrefab != null)
        {
            var labInstance = PrefabUtility.InstantiatePrefab(labPrefab, root.transform) as GameObject;
            labInstance.name = "LabModel";
            labInstance.transform.localPosition = Vector3.zero;
            labInstance.transform.localScale = Vector3.one * 0.7f;
        }

        var collider = root.AddComponent<BoxCollider>();
        collider.center = new Vector3(0f, 3.4f, 0f);
        collider.size = new Vector3(12f, 6.8f, 8f);

        var interact = root.AddComponent<WorldBuildingInteractable>();
        interact.zoneId = "lab";
        interact.displayName = "Upgrade Lab & Shoe Forge";
        interact.bubbleAnchor = CreateAnchor(root.transform, "BubbleAnchor", new Vector3(0f, 7.7f, 0f));
    }

    private static void CreateShopBuilding(Transform parent, Theme theme, Vector3 position)
    {
        var root = new GameObject("Shop");
        root.transform.SetParent(parent, false);
        root.transform.localPosition = position;

        var shopPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_shop.fbx");
        if (shopPrefab != null)
        {
            var shopInstance = PrefabUtility.InstantiatePrefab(shopPrefab, root.transform) as GameObject;
            shopInstance.name = "ShopModel";
            shopInstance.transform.localPosition = Vector3.zero;
            shopInstance.transform.localScale = Vector3.one * 0.7f;
        }

        var collider = root.AddComponent<BoxCollider>();
        collider.center = new Vector3(0f, 3.0f, 0f);
        collider.size = new Vector3(11f, 6f, 7.2f);

        var interact = root.AddComponent<WorldBuildingInteractable>();
        interact.zoneId = "shop";
        interact.displayName = "Holo-Boutique";
        interact.bubbleAnchor = CreateAnchor(root.transform, "BubbleAnchor", new Vector3(0f, 6.5f, 0f));
    }

    private static void CreateMuseumBuilding(Transform parent, Theme theme, Vector3 position)
    {
        var root = new GameObject("Museum");
        root.transform.SetParent(parent, false);
        root.transform.localPosition = position;

        var museumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/athletics_museum.fbx");
        if (museumPrefab != null)
        {
            var museumInstance = PrefabUtility.InstantiatePrefab(museumPrefab, root.transform) as GameObject;
            museumInstance.name = "MuseumModel";
            museumInstance.transform.localPosition = Vector3.zero;
            museumInstance.transform.localScale = Vector3.one * 0.7f;
        }

        var collider = root.AddComponent<BoxCollider>();
        collider.center = new Vector3(0f, 3.2f, 0f);
        collider.size = new Vector3(13f, 6.2f, 9f);

        var interact = root.AddComponent<WorldBuildingInteractable>();
        interact.zoneId = "museum";
        interact.displayName = "Records Museum";
        interact.bubbleAnchor = CreateAnchor(root.transform, "BubbleAnchor", new Vector3(0f, 7.2f, 0f));
    }

    private static void CreateRoadStrip(Transform parent, string name, Vector3 position, Vector3 scale, float rotationY, Material material)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, name, position, scale, material, Quaternion.Euler(0f, rotationY, 0f));
    }

    private static void CreateRoadNode(Transform parent, Vector3 position, float radius, Material material)
    {
        CreatePrimitive(parent, PrimitiveType.Cylinder, "RoadNode", position, new Vector3(radius, 0.06f, radius), material);
    }

    private static void CreateBannerCluster(Transform parent, Vector3 center, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "BannerPole", center + new Vector3(0f, 2.0f, 0f), new Vector3(0.15f, 4f, 0.15f), theme.Metal);
        CreatePrimitive(parent, PrimitiveType.Cube, "Banner", center + new Vector3(0.9f, 2.8f, 0f), new Vector3(1.7f, 1.3f, 0.15f), theme.AccentBlue);
    }

    private static void CreateBenchCluster(Transform parent, Vector3 center, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "BenchSeat", center + new Vector3(0f, 0.25f, 0f), new Vector3(1.6f, 0.18f, 0.45f), theme.Wood);
        CreatePrimitive(parent, PrimitiveType.Cube, "BenchLeg", center + new Vector3(-0.55f, 0.08f, 0f), new Vector3(0.08f, 0.4f, 0.08f), theme.Metal);
        CreatePrimitive(parent, PrimitiveType.Cube, "BenchLeg2", center + new Vector3(0.55f, 0.08f, 0f), new Vector3(0.08f, 0.4f, 0.08f), theme.Metal);
    }

    private static void CreateCampusGate(Transform parent, Vector3 center, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "GateLeft", center + new Vector3(-3.2f, 2.2f, 0f), new Vector3(0.7f, 4.4f, 0.7f), theme.Stone);
        CreatePrimitive(parent, PrimitiveType.Cube, "GateRight", center + new Vector3(3.2f, 2.2f, 0f), new Vector3(0.7f, 4.4f, 0.7f), theme.Stone);
        CreatePrimitive(parent, PrimitiveType.Cube, "GateTop", center + new Vector3(0f, 4.4f, 0f), new Vector3(7.2f, 0.7f, 0.8f), theme.Roof);
        CreatePrimitive(parent, PrimitiveType.Sphere, "GateEmblem", center + new Vector3(0f, 5.3f, 0f), new Vector3(0.95f, 0.95f, 0.95f), theme.AccentGold);
    }

    private static void CreateCentralMonument(Transform parent, Vector3 center, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cylinder, "MonumentBase", center + new Vector3(0f, 0.4f, 0f), new Vector3(2.2f, 0.8f, 2.2f), theme.Concrete);
        CreatePrimitive(parent, PrimitiveType.Cylinder, "MonumentPillar", center + new Vector3(0f, 4.4f, 0f), new Vector3(0.95f, 8.0f, 0.95f), theme.AccentBlue);
        CreatePrimitive(parent, PrimitiveType.Sphere, "MonumentOrb", center + new Vector3(0f, 9.4f, 0f), new Vector3(1.3f, 1.3f, 1.3f), theme.AccentGold);
        CreatePrimitive(parent, PrimitiveType.Cylinder, "MonumentRing", center + new Vector3(0f, 2.0f, 0f), new Vector3(2.8f, 0.18f, 2.8f), theme.AccentRed);
    }

    private static void CreateCampusPerimeter(Transform parent, Theme theme)
    {
        var wallHeight = 1.1f;
        var wallThickness = 0.45f;
        CreatePrimitive(parent, PrimitiveType.Cube, "PerimeterNorth", new Vector3(0f, wallHeight * 0.5f, 33.5f), new Vector3(66f, wallHeight, wallThickness), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "PerimeterSouth", new Vector3(0f, wallHeight * 0.5f, -33.5f), new Vector3(66f, wallHeight, wallThickness), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "PerimeterWest", new Vector3(-33.5f, wallHeight * 0.5f, 0f), new Vector3(wallThickness, wallHeight, 66f), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "PerimeterEast", new Vector3(33.5f, wallHeight * 0.5f, 0f), new Vector3(wallThickness, wallHeight, 66f), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "PerimeterCap", new Vector3(0f, 1.25f, 0f), new Vector3(65.5f, 0.14f, 65.5f), theme.Roof);
    }

    private static void CreateCampusBushes(Transform parent, Theme theme)
    {
        CreateBushRow(parent, new Vector3(-26f, 0f, -16f), 6, 3.5f, theme);
        CreateBushRow(parent, new Vector3(20f, 0f, -16f), 5, 3.5f, theme);
        CreateBushRow(parent, new Vector3(-23f, 0f, 25f), 6, 3.2f, theme);
        CreateBushRow(parent, new Vector3(17f, 0f, 25f), 5, 3.2f, theme);
    }

    private static void CreateBushRow(Transform parent, Vector3 start, int count, float spacing, Theme theme)
    {
        for (var i = 0; i < count; i++)
        {
            var offset = new Vector3(i * spacing, 0f, Mathf.Sin(i * 1.2f) * 0.55f);
            CreatePrimitive(parent, PrimitiveType.Sphere, "Bush", start + offset + new Vector3(0f, 0.35f, 0f), new Vector3(0.8f, 0.55f, 0.8f), theme.Grass);
            CreatePrimitive(parent, PrimitiveType.Sphere, "BushShade", start + offset + new Vector3(0.15f, 0.22f, 0.1f), new Vector3(0.55f, 0.36f, 0.55f), theme.DarkStone);
        }
    }

    private static void CreateCampusParking(Transform parent, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "ParkingPad", new Vector3(0f, 0.01f, -27f), new Vector3(16f, 0.08f, 7f), theme.Concrete);
        CreatePrimitive(parent, PrimitiveType.Cube, "ParkingStripeA", new Vector3(-4.8f, 0.03f, -27f), new Vector3(0.16f, 0.06f, 6f), theme.White);
        CreatePrimitive(parent, PrimitiveType.Cube, "ParkingStripeB", new Vector3(-1.2f, 0.03f, -27f), new Vector3(0.16f, 0.06f, 6f), theme.White);
        CreatePrimitive(parent, PrimitiveType.Cube, "ParkingStripeC", new Vector3(2.4f, 0.03f, -27f), new Vector3(0.16f, 0.06f, 6f), theme.White);
        CreatePrimitive(parent, PrimitiveType.Cube, "ParkingStripeD", new Vector3(6.0f, 0.03f, -27f), new Vector3(0.16f, 0.06f, 6f), theme.White);
        CreatePrimitive(parent, PrimitiveType.Cube, "LotEdge", new Vector3(0f, 0.08f, -23.5f), new Vector3(16f, 0.12f, 0.18f), theme.Road);
    }

    private static void CreateInfoKiosk(Transform parent, Vector3 center, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cylinder, "KioskBase", center + new Vector3(0f, 0.55f, 0f), new Vector3(1.2f, 1.1f, 1.2f), theme.Concrete);
        CreatePrimitive(parent, PrimitiveType.Cube, "KioskRoof", center + new Vector3(0f, 1.65f, 0f), new Vector3(1.6f, 0.18f, 1.6f), theme.Roof);
        CreatePrimitive(parent, PrimitiveType.Cube, "KioskScreen", center + new Vector3(0f, 0.95f, 0.72f), new Vector3(0.92f, 0.72f, 0.08f), theme.AccentBlue);
        CreatePrimitive(parent, PrimitiveType.Cube, "KioskSign", center + new Vector3(0f, 2.05f, 0f), new Vector3(1.35f, 0.36f, 0.12f), theme.AccentGold);
    }

    private static void CreateStadiumSeatingSections(Transform parent, Theme theme)
    {
        CreateSeatingArc(parent, "SeatingNorth", new Vector3(0f, 1.9f, -8.4f), 10.8f, 6, 7, theme.Concrete);
        CreateSeatingArc(parent, "SeatingSouth", new Vector3(0f, 1.9f, 8.4f), 10.8f, 6, 7, theme.Concrete);
        CreateSeatingArc(parent, "SeatingEast", new Vector3(8.8f, 1.9f, 0f), 7.2f, 6, 6, theme.Concrete);
        CreateSeatingArc(parent, "SeatingWest", new Vector3(-8.8f, 1.9f, 0f), 7.2f, 6, 6, theme.Concrete);
    }

    private static void CreateSeatingArc(Transform parent, string name, Vector3 center, float radius, int rows, int segments, Material material)
    {
        for (var row = 0; row < rows; row++)
        {
            var rowRadius = radius - row * 0.45f;
            for (var i = 0; i < segments; i++)
            {
                var t = segments == 1 ? 0.5f : (float)i / (segments - 1);
                var angle = Mathf.Lerp(0.22f, Mathf.PI - 0.22f, t);
                var x = Mathf.Cos(angle) * rowRadius;
                var z = Mathf.Sin(angle) * rowRadius;
                CreatePrimitive(
                    parent,
                    PrimitiveType.Cube,
                    $"{name}_{row}_{i}",
                    center + new Vector3(x, row * 0.32f, z),
                    new Vector3(0.9f, 0.22f, 0.48f),
                    material,
                    Quaternion.Euler(0f, -Mathf.Rad2Deg * angle, 0f)
                );
            }
        }
    }

    private static void CreateStadiumScoreboards(Transform parent, Theme theme)
    {
        CreateScoreboard(parent, new Vector3(0f, 7.2f, -15.8f), new Vector3(5.2f, 2.2f, 0.16f), theme.DarkStone, theme.AccentBlue);
        CreateScoreboard(parent, new Vector3(0f, 7.2f, 15.8f), new Vector3(5.2f, 2.2f, 0.16f), theme.DarkStone, theme.AccentRed);
        CreateScoreboard(parent, new Vector3(-15.8f, 7.2f, 0f), new Vector3(0.16f, 2.2f, 4.8f), theme.DarkStone, theme.AccentGold);
        CreateScoreboard(parent, new Vector3(15.8f, 7.2f, 0f), new Vector3(0.16f, 2.2f, 4.8f), theme.DarkStone, theme.AccentBlue);
    }

    private static void CreateScoreboard(Transform parent, Vector3 center, Vector3 size, Material body, Material glow)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "ScoreboardBody", center, size, body);
        CreatePrimitive(parent, PrimitiveType.Cube, "ScoreboardGlow", center + new Vector3(0f, 0.05f, 0.03f), size * 0.78f, glow);
    }

    private static void CreateStadiumSupportPillars(Transform parent, Theme theme)
    {
        CreateSupportRow(parent, new Vector3(-12.5f, 0f, -11.5f), 4, 6.2f, 0f, theme);
        CreateSupportRow(parent, new Vector3(8.5f, 0f, -11.5f), 4, 6.2f, 0f, theme);
        CreateSupportRow(parent, new Vector3(-12.5f, 0f, 11.5f), 4, 6.2f, 0f, theme);
        CreateSupportRow(parent, new Vector3(8.5f, 0f, 11.5f), 4, 6.2f, 0f, theme);
    }

    private static void CreateSupportRow(Transform parent, Vector3 start, int count, float spacing, float rotationY, Theme theme)
    {
        for (var i = 0; i < count; i++)
        {
            CreatePrimitive(parent, PrimitiveType.Cylinder, "SupportPillar", start + new Vector3(i * spacing, 4.2f, 0f), new Vector3(0.18f, 8.4f, 0.18f), theme.Metal, Quaternion.Euler(0f, rotationY, 0f));
            CreatePrimitive(parent, PrimitiveType.Cube, "SupportCap", start + new Vector3(i * spacing, 8.8f, 0f), new Vector3(0.55f, 0.18f, 0.55f), theme.Roof);
        }
    }

    private static void CreateStadiumRoofRibs(Transform parent, Theme theme)
    {
        for (var i = -5; i <= 5; i++)
        {
            var x = i * 2.8f;
            CreatePrimitive(parent, PrimitiveType.Cube, "RoofRibNorth", new Vector3(x, 9.2f, -6.1f), new Vector3(0.18f, 0.18f, 8.0f), theme.Metal);
            CreatePrimitive(parent, PrimitiveType.Cube, "RoofRibSouth", new Vector3(x, 9.2f, 6.1f), new Vector3(0.18f, 0.18f, 8.0f), theme.Metal);
        }
    }

    private static void CreateBuildingPad(Transform parent, string name, Vector3 position, Vector3 scale, Material material)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, name, position, scale, material);
    }

    private static void CreateTreeRow(Transform parent, Vector3 start, int count, float spacing, float jitter, Theme theme)
    {
        for (var i = 0; i < count; i++)
        {
            var offset = new Vector3(0f, 0f, i * spacing);
            var pos = start + offset + new Vector3(Mathf.Sin(i * 1.4f) * jitter, 0f, Mathf.Cos(i * 0.7f) * 0.25f);
            CreateTree(parent, pos, 1f + ((i % 3) * 0.12f), theme);
        }
    }

    private static void CreateTreeCluster(Transform parent, Vector3 center, int count, Theme theme)
    {
        for (var i = 0; i < count; i++)
        {
            var angle = (Mathf.PI * 2f / count) * i;
            var offset = new Vector3(Mathf.Cos(angle) * 2.0f, 0f, Mathf.Sin(angle) * 1.8f);
            CreateTree(parent, center + offset, 0.95f + (i * 0.03f), theme);
        }
    }

    private static void CreateTree(Transform parent, Vector3 position, float scale, Theme theme)
    {
        var tree = new GameObject("Tree");
        tree.transform.SetParent(parent, false);
        tree.transform.localPosition = position;

        CreatePrimitive(tree.transform, PrimitiveType.Cylinder, "Trunk", new Vector3(0f, 0.9f, 0f), new Vector3(0.28f * scale, 1.8f * scale, 0.28f * scale), theme.Wood);
        CreatePrimitive(tree.transform, PrimitiveType.Sphere, "CrownA", new Vector3(0f, 2.1f, 0f), new Vector3(1.4f * scale, 1.1f * scale, 1.4f * scale), theme.Grass);
        CreatePrimitive(tree.transform, PrimitiveType.Sphere, "CrownB", new Vector3(0.4f * scale, 2.35f, 0.2f * scale), new Vector3(1.0f * scale, 0.9f * scale, 1.0f * scale), theme.Grass);
        CreatePrimitive(tree.transform, PrimitiveType.Sphere, "CrownC", new Vector3(-0.3f * scale, 2.2f, -0.3f * scale), new Vector3(0.9f * scale, 0.8f * scale, 0.9f * scale), theme.Grass);
    }

    private static void CreateColumn(Transform parent, Vector3 position, Material material)
    {
        var column = new GameObject("Column");
        column.transform.SetParent(parent, false);
        column.transform.localPosition = position;

        CreatePrimitive(column.transform, PrimitiveType.Cylinder, "Shaft", new Vector3(0f, 1.1f, 0f), new Vector3(0.38f, 2.2f, 0.38f), material);
        CreatePrimitive(column.transform, PrimitiveType.Cube, "Cap", new Vector3(0f, 2.45f, 0f), new Vector3(0.52f, 0.16f, 0.52f), material);
    }

    private static void CreateLampLine(Transform parent, Vector3 start, int count, float spacing, float rotationY, Theme theme)
    {
        for (var i = 0; i < count; i++)
        {
            CreateLampPost(parent, start + new Vector3(i * spacing, 0f, 0f), rotationY, theme);
        }
    }

    private static void CreateLampPost(Transform parent, Vector3 position, float rotationY, Theme theme)
    {
        var lamp = new GameObject("LampPost");
        lamp.transform.SetParent(parent, false);
        lamp.transform.localPosition = position;
        lamp.transform.localRotation = Quaternion.Euler(0f, rotationY, 0f);

        CreatePrimitive(lamp.transform, PrimitiveType.Cylinder, "Pole", new Vector3(0f, 2.1f, 0f), new Vector3(0.14f, 4.2f, 0.14f), theme.Metal);
        CreatePrimitive(lamp.transform, PrimitiveType.Cube, "Arm", new Vector3(0.0f, 4.2f, 0.35f), new Vector3(0.8f, 0.1f, 0.1f), theme.Metal);
        CreatePrimitive(lamp.transform, PrimitiveType.Sphere, "Light", new Vector3(0.58f, 4.2f, 0.35f), new Vector3(0.26f, 0.26f, 0.26f), theme.AccentGold);
    }

    private static void CreateHill(Transform parent, Vector3 position, Vector3 scale, Material material)
    {
        CreatePrimitive(parent, PrimitiveType.Sphere, "Hill", position, scale, material);
    }

    private static void CreateStadiumLightTowers(Transform parent, Theme theme)
    {
        CreateLightTower(parent, new Vector3(-14f, 0f, 0f), theme);
        CreateLightTower(parent, new Vector3(14f, 0f, 0f), theme);
        CreateLightTower(parent, new Vector3(0f, 0f, 12f), theme);
        CreateLightTower(parent, new Vector3(0f, 0f, -12f), theme);
    }

    private static void CreateLightTower(Transform parent, Vector3 position, Theme theme)
    {
        var tower = new GameObject("LightTower");
        tower.transform.SetParent(parent, false);
        tower.transform.localPosition = position;

        CreatePrimitive(tower.transform, PrimitiveType.Cylinder, "Pole", new Vector3(0f, 5f, 0f), new Vector3(0.16f, 10f, 0.16f), theme.Metal);
        CreatePrimitive(tower.transform, PrimitiveType.Cube, "LightBar", new Vector3(0f, 10.1f, 0f), new Vector3(2.6f, 0.2f, 0.6f), theme.White);
        for (var i = -1; i <= 1; i++)
        {
            CreatePrimitive(tower.transform, PrimitiveType.Sphere, "Lamp", new Vector3(i * 0.75f, 10.0f, 0f), new Vector3(0.22f, 0.22f, 0.22f), theme.AccentGold);
        }
    }

    private static void CreateCrowdDots(Transform parent, Theme theme)
    {
        for (var ring = 0; ring < 3; ring++)
        {
            var radiusX = 14.5f - ring * 0.8f;
            var radiusZ = 10.8f - ring * 0.65f;
            var count = 28 + ring * 8;
            for (var i = 0; i < count; i++)
            {
                var angle = (Mathf.PI * 2f / count) * i;
                if (i % 2 == 0)
                {
                    var pos = new Vector3(Mathf.Cos(angle) * radiusX, 5.2f + ring * 0.6f, Mathf.Sin(angle) * radiusZ);
                    CreatePrimitive(parent, PrimitiveType.Sphere, "CrowdDot", pos, new Vector3(0.10f, 0.10f, 0.10f), ring == 0 ? theme.AccentGold : theme.White);
                }
            }
        }
    }

    private static void CreateEntranceTunnels(Transform parent, Theme theme)
    {
        CreatePrimitive(parent, PrimitiveType.Cube, "TunnelNorth", new Vector3(0f, 1.25f, -13.3f), new Vector3(2.6f, 2.2f, 0.9f), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "TunnelSouth", new Vector3(0f, 1.25f, 13.3f), new Vector3(2.6f, 2.2f, 0.9f), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "TunnelWest", new Vector3(-15.3f, 1.25f, 0f), new Vector3(0.9f, 2.2f, 2.6f), theme.DarkStone);
        CreatePrimitive(parent, PrimitiveType.Cube, "TunnelEast", new Vector3(15.3f, 1.25f, 0f), new Vector3(0.9f, 2.2f, 2.6f), theme.DarkStone);
    }

    private static void CreateOvalRoof(Transform parent, Vector3 center, Vector2 radii, float bandWidth, float bandHeight, int segments, Material material)
    {
        CreateOvalRing(parent, "RoofRing", center, radii, bandWidth, bandHeight, segments, material);
    }

    private static void CreateOvalRing(Transform parent, string name, Vector3 center, Vector2 radii, float bandWidth, float bandHeight, int segments, Material material)
    {
        for (var i = 0; i < segments; i++)
        {
            var angle = (Mathf.PI * 2f * i) / segments;
            var nextAngle = (Mathf.PI * 2f * (i + 1)) / segments;

            var p = new Vector3(Mathf.Cos(angle) * radii.x, 0f, Mathf.Sin(angle) * radii.y);
            var next = new Vector3(Mathf.Cos(nextAngle) * radii.x, 0f, Mathf.Sin(nextAngle) * radii.y);
            var tangent = (next - p).normalized;
            var length = Vector3.Distance(p, next) * 1.08f;

            var segment = CreatePrimitive(
                parent,
                PrimitiveType.Cube,
                $"{name}_{i}",
                center + p,
                new Vector3(bandWidth, bandHeight, length),
                material,
                Quaternion.LookRotation(tangent, Vector3.up)
            );
            segment.transform.position = center + p;
        }
    }

    private static Transform CreateAnchor(Transform parent, string name, Vector3 localPosition)
    {
        var anchor = new GameObject(name).transform;
        anchor.SetParent(parent, false);
        anchor.localPosition = localPosition;
        return anchor;
    }

    private static GameObject CreatePrimitive(Transform parent, PrimitiveType type, string name, Vector3 localPosition, Vector3 localScale, Material material, Quaternion? localRotation = null)
    {
        var go = GameObject.CreatePrimitive(type);
        go.name = name;
        go.transform.SetParent(parent, false);
        go.transform.localPosition = localPosition;
        go.transform.localScale = localScale;
        if (localRotation.HasValue)
        {
            go.transform.localRotation = localRotation.Value;
        }

        var renderer = go.GetComponent<Renderer>();
        if (renderer != null)
        {
            renderer.sharedMaterial = material;
        }

        return go;
    }

    private static GameObject CreatePanel(Transform parent, string name, Color color)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        var image = go.AddComponent<Image>();
        image.color = color;
        return go;
    }

    private static Button CreateButton(Transform parent, string name, string label, Color color)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        var image = go.AddComponent<Image>();
        image.color = color;
        var button = go.AddComponent<Button>();
        var text = CreateText(go.transform, "Label", label, 22, TextAnchor.MiddleCenter, Color.white, true);
        Stretch(text.GetComponent<RectTransform>(), 0f, 0f, 0f, 0f);
        return button;
    }

    private static TextMeshProUGUI CreateText(Transform parent, string name, string value, int fontSize, TextAnchor anchor, Color color, bool bold)
    {
        var go = new GameObject(name);
        go.transform.SetParent(parent, false);
        var text = go.AddComponent<TextMeshProUGUI>();
        text.text = value;
        text.fontSize = fontSize;
        text.alignment = ConvertAlignment(anchor);
        text.color = color;
        text.richText = true;
        text.textWrappingMode = TextWrappingModes.Normal;
        text.overflowMode = TextOverflowModes.Overflow;
        if (bold)
        {
            text.fontStyle = FontStyles.Bold;
        }

        var rect = go.GetComponent<RectTransform>();
        rect.anchorMin = Vector2.zero;
        rect.anchorMax = Vector2.one;
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;
        return text;
    }

    private static TextAlignmentOptions ConvertAlignment(TextAnchor anchor)
    {
        return anchor switch
        {
            TextAnchor.UpperLeft => TextAlignmentOptions.TopLeft,
            TextAnchor.UpperCenter => TextAlignmentOptions.Top,
            TextAnchor.UpperRight => TextAlignmentOptions.TopRight,
            TextAnchor.MiddleLeft => TextAlignmentOptions.Left,
            TextAnchor.MiddleCenter => TextAlignmentOptions.Center,
            TextAnchor.MiddleRight => TextAlignmentOptions.Right,
            TextAnchor.LowerLeft => TextAlignmentOptions.BottomLeft,
            TextAnchor.LowerCenter => TextAlignmentOptions.Bottom,
            TextAnchor.LowerRight => TextAlignmentOptions.BottomRight,
            _ => TextAlignmentOptions.Center
        };
    }

    private static void Stretch(RectTransform rectTransform, float left, float right, float top, float bottom)
    {
        rectTransform.anchorMin = Vector2.zero;
        rectTransform.anchorMax = Vector2.one;
        rectTransform.offsetMin = new Vector2(left, bottom);
        rectTransform.offsetMax = new Vector2(-right, -top);
    }

    private static void Place(RectTransform rectTransform, float x, float y, float width, float height)
    {
        rectTransform.anchorMin = new Vector2(0f, 1f);
        rectTransform.anchorMax = new Vector2(0f, 1f);
        rectTransform.pivot = new Vector2(0f, 1f);
        rectTransform.anchoredPosition = new Vector2(x, y);
        rectTransform.sizeDelta = new Vector2(width, height);
    }

    private static Material EnsureMaterial(string name, Color color, float metallic, float smoothness)
    {
        var path = $"{MaterialRoot}/{name}.mat";
        var existing = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (existing != null)
        {
            return existing;
        }

        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        var material = new Material(shader)
        {
            name = name
        };
        material.SetColor("_BaseColor", color);
        material.color = color;
        material.SetFloat("_Metallic", metallic);
        material.SetFloat("_Smoothness", smoothness);

        // Assign PBR textures when available
        if (name == "Grass")
        {
            var albedo = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Color.jpg");
            var normal = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Grass004/Normal.jpg");
            if (albedo != null) { material.SetTexture("_BaseMap", albedo); material.SetTextureScale("_BaseMap", new Vector2(24f, 24f)); }
            if (normal != null) { material.SetTexture("_BumpMap", normal); material.EnableKeyword("_NORMALMAP"); }
        }
        else if (name == "Concrete" || name == "Stone" || name == "DarkStone")
        {
            var albedo = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Concrete034/Color.jpg");
            var normal = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Concrete034/Normal.jpg");
            if (albedo != null) { material.SetTexture("_BaseMap", albedo); material.SetTextureScale("_BaseMap", new Vector2(16f, 16f)); }
            if (normal != null) { material.SetTexture("_BumpMap", normal); material.EnableKeyword("_NORMALMAP"); }
        }
        else if (name == "Metal")
        {
            var albedo = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Metal032/Color.jpg");
            var normal = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/Art/PBR/Metal032/Normal.jpg");
            if (albedo != null) { material.SetTexture("_BaseMap", albedo); material.SetTextureScale("_BaseMap", new Vector2(8f, 8f)); }
            if (normal != null) { material.SetTexture("_BumpMap", normal); material.EnableKeyword("_NORMALMAP"); }
        }

        AssetDatabase.CreateAsset(material, path);
        return material;
    }

    private static void EnsureDirectionalLight()
    {
        var lightGo = new GameObject("Directional Light");
        var light = lightGo.AddComponent<Light>();
        light.type = LightType.Directional;
        light.intensity = 1.28f;
        light.color = new Color(1.0f, 0.98f, 0.95f, 1f);
        lightGo.transform.rotation = Quaternion.Euler(52f, -32f, 0f);
    }

    private static Camera EnsureMainCamera()
    {
        var cameraGo = new GameObject("Main Camera");
        cameraGo.tag = "MainCamera";
        var camera = cameraGo.AddComponent<Camera>();
        camera.clearFlags = CameraClearFlags.Skybox;
        camera.backgroundColor = new Color(0.62f, 0.80f, 0.95f, 1f);
        camera.farClipPlane = 220f;
        camera.nearClipPlane = 0.05f;
        cameraGo.AddComponent<AudioListener>();
        return camera;
    }

    private static void SetupMainMapCamera(Camera camera)
    {
        camera.transform.position = new Vector3(0f, 22f, -30f);
        camera.transform.rotation = Quaternion.Euler(28f, 0f, 0f);
        camera.fieldOfView = 42f;
        var controller = camera.gameObject.AddComponent<WorldMapCameraController>();
        controller.target = new GameObject("MapFocus").transform;
        controller.target.position = Vector3.zero;
        controller.distance = 30f;
        controller.minDistance = 20f;
        controller.maxDistance = 44f;
        controller.yaw = 10f;
        controller.pitch = 30f;
    }

    private static void SetupStadiumCamera(Camera camera)
    {
        camera.transform.position = new Vector3(0f, 9f, -18f);
        camera.transform.rotation = Quaternion.Euler(16f, 0f, 0f);
    }

    private static void AddRoofUnits(Transform parent, Theme theme, Vector3 basePosition, int count, float spacing, float height, Material material)
    {
        for (var i = 0; i < count; i++)
        {
            CreatePrimitive(parent, PrimitiveType.Cube, $"RoofUnit_{i}", basePosition + new Vector3((i - (count - 1) * 0.5f) * spacing, height, 0f), new Vector3(0.95f, 0.55f, 0.8f), material);
        }
    }

    private static void AddWindowStrips(Transform parent, Theme theme, Vector3 basePosition, int count, float spacing, Material material)
    {
        for (var i = 0; i < count; i++)
        {
            CreatePrimitive(parent, PrimitiveType.Cube, $"Window_{i}", basePosition + new Vector3(0f, i * 0.95f, 0f), new Vector3(spacing, 0.2f, 0.12f), material);
        }
    }
}
