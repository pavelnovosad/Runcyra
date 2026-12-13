using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Master Photorealistic Campus Pro-Shop Aesthetic Enricher.
    /// Replaces the legacy shop placeholder with the Master 3D Flagship Boutique Building,
    /// instantiates holographic pedestals, mannequin showcases, and smart telemetry kiosks with premium lighting.
    /// </summary>
    public static class CampusStoreVisualEnricher
    {
        [MenuItem("RunCyra/🛍️ Enrich Campus Store to AAA Photorealism", false, -83)]
        public static void EnrichCampusStoreVisuals()
        {
            // 1. Upgrade Campus Main Map Building
            string mainMapPath = "Assets/Scenes/MainMapScene.unity";
            if (File.Exists(mainMapPath))
            {
                var scene = EditorSceneManager.OpenScene(mainMapPath, OpenSceneMode.Single);
                var worldRoot = GameObject.Find("WorldRoot") ?? new GameObject("WorldRoot");

                // Locate existing shop building or replace it
                var oldShop = GameObject.Find("Building_ProShop");
                Vector3 shopPos = oldShop != null ? oldShop.transform.position : new Vector3(45f, 0f, -10f);
                Quaternion shopRot = oldShop != null ? oldShop.transform.rotation : Quaternion.identity;

                if (oldShop != null)
                {
                    Undo.DestroyObjectImmediate(oldShop);
                }

                var shopPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Flagship_ProShop_Boutique_3D.fbx");
                if (shopPrefab != null)
                {
                    var shopInstance = PrefabUtility.InstantiatePrefab(shopPrefab, worldRoot.transform) as GameObject;
                    shopInstance.name = "Building_ProShop";
                    shopInstance.transform.position = shopPos;
                    shopInstance.transform.rotation = shopRot;
                }

                // Add retail flow engine if not present
                if (worldRoot.GetComponent<RunCyra.Economy.CampusStoreCustomerFlowEngine>() == null)
                {
                    worldRoot.AddComponent<RunCyra.Economy.CampusStoreCustomerFlowEngine>();
                }

                EditorSceneManager.MarkSceneDirty(scene);
                EditorSceneManager.SaveScene(scene);
            }

            // 2. Upgrade Shop Overlay Showroom Scene if it exists
            string shopScenePath = "Assets/Scenes/ShopOverlay.unity";
            if (File.Exists(shopScenePath))
            {
                var shopScene = EditorSceneManager.OpenScene(shopScenePath, OpenSceneMode.Single);
                var shopRoot = GameObject.Find("ShopRoot") ?? GameObject.Find("WorldRoot") ?? new GameObject("ShopRoot");

                // Instantiate Master Holographic Pedestal
                var pedPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Holographic_Shoe_Pedestal_3D.fbx");
                if (pedPrefab != null && GameObject.Find("Campus_Shop_Holographic_Pedestal") == null)
                {
                    var ped = PrefabUtility.InstantiatePrefab(pedPrefab, shopRoot.transform) as GameObject;
                    ped.name = "Campus_Shop_Holographic_Pedestal";
                    ped.transform.localPosition = new Vector3(0f, 0f, 2.5f);
                }

                // Instantiate Master Mannequin Showcase
                var manPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Apparel_Mannequin_Showcase_3D.fbx");
                if (manPrefab != null && GameObject.Find("Campus_Shop_Apparel_Mannequin") == null)
                {
                    var man = PrefabUtility.InstantiatePrefab(manPrefab, shopRoot.transform) as GameObject;
                    man.name = "Campus_Shop_Apparel_Mannequin";
                    man.transform.localPosition = new Vector3(-2.8f, 0f, 3.2f);
                    man.transform.localRotation = Quaternion.Euler(0, 30f, 0);
                }

                // Instantiate Master Smart Telemetry Kiosk
                var kioskPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Smart_Telemetry_Kiosk_3D.fbx");
                if (kioskPrefab != null && GameObject.Find("Campus_Shop_Telemetry_Kiosk") == null)
                {
                    var kiosk = PrefabUtility.InstantiatePrefab(kioskPrefab, shopRoot.transform) as GameObject;
                    kiosk.name = "Campus_Shop_Telemetry_Kiosk";
                    kiosk.transform.localPosition = new Vector3(2.8f, 0f, 3.2f);
                    kiosk.transform.localRotation = Quaternion.Euler(0, -30f, 0);
                }

                // Instantiate Master 3D Foot Scanner & CNC Carbon Milling Station
                var scanPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_3D_FootScanner_Milling_Station_3D.fbx");
                if (scanPrefab != null && GameObject.Find("Campus_Shop_FootScanner_Station") == null)
                {
                    var scan = PrefabUtility.InstantiatePrefab(scanPrefab, shopRoot.transform) as GameObject;
                    scan.name = "Campus_Shop_FootScanner_Station";
                    scan.transform.localPosition = new Vector3(-4.5f, 0f, 5.0f);
                    scan.transform.localRotation = Quaternion.Euler(0, 45f, 0);
                }

                // Instantiate Master Curved 8K LED Brand Wall Screen
                var ledPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Curved_LED_BrandWall_3D.fbx");
                if (ledPrefab != null && GameObject.Find("Campus_Shop_Curved_LED_BrandWall") == null)
                {
                    var led = PrefabUtility.InstantiatePrefab(ledPrefab, shopRoot.transform) as GameObject;
                    led.name = "Campus_Shop_Curved_LED_BrandWall";
                    led.transform.localPosition = new Vector3(0f, 0f, 6.8f);
                }

                // Instantiate Master VIP Lounge & Cashwrap Granite Counter
                var countPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_VIP_Lounge_Cashwrap_Counter_3D.fbx");
                if (countPrefab != null && GameObject.Find("Campus_Shop_VIP_Cashwrap_Counter") == null)
                {
                    var count = PrefabUtility.InstantiatePrefab(countPrefab, shopRoot.transform) as GameObject;
                    count.name = "Campus_Shop_VIP_Cashwrap_Counter";
                    count.transform.localPosition = new Vector3(4.5f, 0f, 5.0f);
                    count.transform.localRotation = Quaternion.Euler(0, -45f, 0);
                }

                // Instantiate Master Sprint Treadmill 1000 FPS Gait Analysis Station
                var treadPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Sprint_Treadmill_Gait_Station_3D.fbx");
                if (treadPrefab != null && GameObject.Find("Campus_Shop_Sprint_Treadmill_Gait") == null)
                {
                    var tread = PrefabUtility.InstantiatePrefab(treadPrefab, shopRoot.transform) as GameObject;
                    tread.name = "Campus_Shop_Sprint_Treadmill_Gait";
                    tread.transform.localPosition = new Vector3(-6.2f, 0f, 2.5f);
                    tread.transform.localRotation = Quaternion.Euler(0, 90f, 0);
                }

                // Instantiate Master Spike Pin Precision Torque Wrench Workbench
                var wrenchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Spike_Torque_Wrench_Station_3D.fbx");
                if (wrenchPrefab != null && GameObject.Find("Campus_Shop_Spike_Torque_Wrench") == null)
                {
                    var wrench = PrefabUtility.InstantiatePrefab(wrenchPrefab, shopRoot.transform) as GameObject;
                    wrench.name = "Campus_Shop_Spike_Torque_Wrench";
                    wrench.transform.localPosition = new Vector3(6.2f, 0f, 2.5f);
                    wrench.transform.localRotation = Quaternion.Euler(0, -90f, 0);
                }

                // Instantiate Master Ultrasonic Hydrophobic Nanocoat & Thermal Pre-Warming Chamber
                var nanoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Ultrasonic_Nanocoat_Chamber_3D.fbx");
                if (nanoPrefab != null && GameObject.Find("Campus_Shop_Ultrasonic_Nanocoat_Chamber") == null)
                {
                    var nano = PrefabUtility.InstantiatePrefab(nanoPrefab, shopRoot.transform) as GameObject;
                    nano.name = "Campus_Shop_Ultrasonic_Nanocoat_Chamber";
                    nano.transform.localPosition = new Vector3(0f, 0f, -3.2f);
                }

                // Instantiate Master Laser Engraving Customizer Station
                var laserPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Laser_Engraving_Customizer_3D.fbx");
                if (laserPrefab != null && GameObject.Find("Campus_Shop_Laser_Engraver") == null)
                {
                    var laser = PrefabUtility.InstantiatePrefab(laserPrefab, shopRoot.transform) as GameObject;
                    laser.name = "Campus_Shop_Laser_Engraver";
                    laser.transform.localPosition = new Vector3(-3.8f, 0f, -3.2f);
                }

                // Instantiate Master Cylindrical Wind Tunnel Suit Fitting Booth
                var boothPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_WindTunnel_SuitFitting_Booth_3D.fbx");
                if (boothPrefab != null && GameObject.Find("Campus_Shop_Aero_Wind_Booth") == null)
                {
                    var booth = PrefabUtility.InstantiatePrefab(boothPrefab, shopRoot.transform) as GameObject;
                    booth.name = "Campus_Shop_Aero_Wind_Booth";
                    booth.transform.localPosition = new Vector3(3.8f, 0f, -3.2f);
                }

                // Instantiate Master VIP Diamond Member Locker & Hydration Lounge
                var vipPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_VIP_Locker_JuiceBar_Lounge_3D.fbx");
                if (vipPrefab != null && GameObject.Find("Campus_Shop_VIP_Locker_Lounge") == null)
                {
                    var vip = PrefabUtility.InstantiatePrefab(vipPrefab, shopRoot.transform) as GameObject;
                    vip.name = "Campus_Shop_VIP_Locker_Lounge";
                    vip.transform.localPosition = new Vector3(0f, 0f, -6.5f);
                }

                // Instantiate Master Spike Plate Pneumatic Flex Calibrator Workstation
                var flexPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_SpikePlate_Flex_Calibrator_3D.fbx");
                if (flexPrefab != null && GameObject.Find("Campus_Shop_Spike_Flex_Calibrator") == null)
                {
                    var flex = PrefabUtility.InstantiatePrefab(flexPrefab, shopRoot.transform) as GameObject;
                    flex.name = "Campus_Shop_Spike_Flex_Calibrator";
                    flex.transform.localPosition = new Vector3(-6.2f, 0f, -3.2f);
                    flex.transform.localRotation = Quaternion.Euler(0, 45f, 0);
                }

                // Instantiate Master Full-Length AR Smart Eyewear Mirror
                var mirrorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Smart_Eyewear_Fitting_Mirror_3D.fbx");
                if (mirrorPrefab != null && GameObject.Find("Campus_Shop_AR_Smart_Mirror") == null)
                {
                    var mirror = PrefabUtility.InstantiatePrefab(mirrorPrefab, shopRoot.transform) as GameObject;
                    mirror.name = "Campus_Shop_AR_Smart_Mirror";
                    mirror.transform.localPosition = new Vector3(6.2f, 0f, -3.2f);
                    mirror.transform.localRotation = Quaternion.Euler(0, -45f, 0);
                }

                // Instantiate Master RFID Autonomous Mobile Checkout Gate
                var rfidPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_RFID_Smart_Checkout_Gate_3D.fbx");
                if (rfidPrefab != null && GameObject.Find("Campus_Shop_RFID_Checkout_Gate") == null)
                {
                    var rfid = PrefabUtility.InstantiatePrefab(rfidPrefab, shopRoot.transform) as GameObject;
                    rfid.name = "Campus_Shop_RFID_Checkout_Gate";
                    rfid.transform.localPosition = new Vector3(0f, 0f, -9.2f);
                }

                // Instantiate Master Cryo-Traction Rubber Outsole Micro-Siping Bench
                var sipePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_CryoTraction_Siping_Bench_3D.fbx");
                if (sipePrefab != null && GameObject.Find("Campus_Shop_Cryo_Siping_Bench") == null)
                {
                    var sipe = PrefabUtility.InstantiatePrefab(sipePrefab, shopRoot.transform) as GameObject;
                    sipe.name = "Campus_Shop_Cryo_Siping_Bench";
                    sipe.transform.localPosition = new Vector3(-8.2f, 0f, -3.2f);
                    sipe.transform.localRotation = Quaternion.Euler(0, 90f, 0);
                }

                // Instantiate Master Throwing Implements & Biometric Grip Dynamometer Bench
                var throwPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Throwing_Implement_Grip_Bench_3D.fbx");
                if (throwPrefab != null && GameObject.Find("Campus_Shop_Throwing_Gear_Bench") == null)
                {
                    var th = PrefabUtility.InstantiatePrefab(throwPrefab, shopRoot.transform) as GameObject;
                    th.name = "Campus_Shop_Throwing_Gear_Bench";
                    th.transform.localPosition = new Vector3(8.2f, 0f, -3.2f);
                    th.transform.localRotation = Quaternion.Euler(0, -90f, 0);
                }

                // Instantiate Master Automated Smart Shoebox Packaging Dispenser Tower
                var dispPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Smart_Shoebox_Dispenser_3D.fbx");
                if (dispPrefab != null && GameObject.Find("Campus_Shop_Shoebox_Dispenser_Tower") == null)
                {
                    var dt = PrefabUtility.InstantiatePrefab(dispPrefab, shopRoot.transform) as GameObject;
                    dt.name = "Campus_Shop_Shoebox_Dispenser_Tower";
                    dt.transform.localPosition = new Vector3(3.2f, 0f, -9.2f);
                }

                // Instantiate Master Rapid Ultrasonic Spike Cavitation Wash Basin
                var washPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Ultrasonic_Spike_Wash_Basin_3D.fbx");
                if (washPrefab != null && GameObject.Find("Campus_Shop_Spike_Wash_Basin") == null)
                {
                    var wash = PrefabUtility.InstantiatePrefab(washPrefab, shopRoot.transform) as GameObject;
                    wash.name = "Campus_Shop_Spike_Wash_Basin";
                    wash.transform.localPosition = new Vector3(-3.2f, 0f, -9.2f);
                }

                // Instantiate Master Smartwatch GNSS & PPG Heart Rate Calibration Kiosk
                var watchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Smartwatch_Sensor_Calibration_Station_3D.fbx");
                if (watchPrefab != null && GameObject.Find("Campus_Shop_Smartwatch_Station") == null)
                {
                    var ws = PrefabUtility.InstantiatePrefab(watchPrefab, shopRoot.transform) as GameObject;
                    ws.name = "Campus_Shop_Smartwatch_Station";
                    ws.transform.localPosition = new Vector3(-8.2f, 0f, 2.5f);
                    ws.transform.localRotation = Quaternion.Euler(0, 90f, 0);
                }

                // Instantiate Master Precision Pole Vault Carbon Flex Rating Rack
                var polePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_PoleVault_Carbon_Rating_Rack_3D.fbx");
                if (polePrefab != null && GameObject.Find("Campus_Shop_PoleVault_Rack") == null)
                {
                    var pr = PrefabUtility.InstantiatePrefab(polePrefab, shopRoot.transform) as GameObject;
                    pr.name = "Campus_Shop_PoleVault_Rack";
                    pr.transform.localPosition = new Vector3(8.2f, 0f, 2.5f);
                    pr.transform.localRotation = Quaternion.Euler(0, -90f, 0);
                }

                // Instantiate Master Relay Baton Blind Passing Telemetry Bench
                var batonPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_RelayBaton_Passing_Bench_3D.fbx");
                if (batonPrefab != null && GameObject.Find("Campus_Shop_Relay_Baton_Bench") == null)
                {
                    var baton = PrefabUtility.InstantiatePrefab(batonPrefab, shopRoot.transform) as GameObject;
                    baton.name = "Campus_Shop_Relay_Baton_Bench";
                    baton.transform.localPosition = new Vector3(-8.2f, 0f, 6.2f);
                    baton.transform.localRotation = Quaternion.Euler(0, 90f, 0);
                }

                // Instantiate Master Olympic Starting Block Angle & Launch Sensor Calibrator
                var blockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_StartingBlock_Angle_Calibrator_3D.fbx");
                if (blockPrefab != null && GameObject.Find("Campus_Shop_Starting_Block_Bench") == null)
                {
                    var block = PrefabUtility.InstantiatePrefab(blockPrefab, shopRoot.transform) as GameObject;
                    block.name = "Campus_Shop_Starting_Block_Bench";
                    block.transform.localPosition = new Vector3(8.2f, 0f, 6.2f);
                    block.transform.localRotation = Quaternion.Euler(0, -90f, 0);
                }

                // Instantiate Master Olympic Gold Medal Winner Hall-of-Fame Signature Vitrine
                var vitPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Olympic_Medal_Signature_Vitrine_3D.fbx");
                if (vitPrefab != null && GameObject.Find("Campus_Shop_Olympic_Medal_Vitrine") == null)
                {
                    var vit = PrefabUtility.InstantiatePrefab(vitPrefab, shopRoot.transform) as GameObject;
                    vit.name = "Campus_Shop_Olympic_Medal_Vitrine";
                    vit.transform.localPosition = new Vector3(0f, 0f, 9.2f);
                }

                // Instantiate Master Strobe & Acoustic Gun Reaction Trainer
                var strobePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Strobe_Reaction_Trainer_3D.fbx");
                if (strobePrefab != null && GameObject.Find("Campus_Shop_Strobe_Reaction_Trainer") == null)
                {
                    var st = PrefabUtility.InstantiatePrefab(strobePrefab, shopRoot.transform) as GameObject;
                    st.name = "Campus_Shop_Strobe_Reaction_Trainer";
                    st.transform.localPosition = new Vector3(-6.2f, 0f, 9.2f);
                }

                // Instantiate Master Compression Boots Recovery Recliner Lounge
                var bootsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Compression_Boots_Lounge_3D.fbx");
                if (bootsPrefab != null && GameObject.Find("Campus_Shop_Compression_Boots_Lounge") == null)
                {
                    var bl = PrefabUtility.InstantiatePrefab(bootsPrefab, shopRoot.transform) as GameObject;
                    bl.name = "Campus_Shop_Compression_Boots_Lounge";
                    bl.transform.localPosition = new Vector3(6.2f, 0f, 9.2f);
                }

                // Instantiate Master Jump Takeoff Board Penetration & Traction Rig
                var jumpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_JumpBoard_Spike_Traction_Rig_3D.fbx");
                if (jumpPrefab != null && GameObject.Find("Campus_Shop_Jump_Takeoff_Rig") == null)
                {
                    var jr = PrefabUtility.InstantiatePrefab(jumpPrefab, shopRoot.transform) as GameObject;
                    jr.name = "Campus_Shop_Jump_Takeoff_Rig";
                    jr.transform.localPosition = new Vector3(0f, 0f, 12.0f);
                }

                // Instantiate Master High-Jump Crossbar Flex & LiDAR Laser Calibration Tower
                var barPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Crossbar_Laser_Tower_3D.fbx");
                if (barPrefab != null && GameObject.Find("Campus_Shop_Crossbar_Laser_Tower") == null)
                {
                    var bt = PrefabUtility.InstantiatePrefab(barPrefab, shopRoot.transform) as GameObject;
                    bt.name = "Campus_Shop_Crossbar_Laser_Tower";
                    bt.transform.localPosition = new Vector3(-6.2f, 0f, 12.0f);
                }

                // Instantiate Master Competition Hurdle Counterbalance & Tipping Force Rig
                var hurdlePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Hurdle_Tipping_Force_Rig_3D.fbx");
                if (hurdlePrefab != null && GameObject.Find("Campus_Shop_Hurdle_Tipping_Rig") == null)
                {
                    var hr = PrefabUtility.InstantiatePrefab(hurdlePrefab, shopRoot.transform) as GameObject;
                    hr.name = "Campus_Shop_Hurdle_Tipping_Rig";
                    hr.transform.localPosition = new Vector3(6.2f, 0f, 12.0f);
                }

                // Instantiate Master Diamond League 3D Holographic World Tour Globe Dais
                var globePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Holographic_WorldTour_Globe_3D.fbx");
                if (globePrefab != null && GameObject.Find("Campus_Shop_Holo_WorldTour_Globe") == null)
                {
                    var gl = PrefabUtility.InstantiatePrefab(globePrefab, shopRoot.transform) as GameObject;
                    gl.name = "Campus_Shop_Holo_WorldTour_Globe";
                    gl.transform.localPosition = new Vector3(0f, 0f, 15.0f);
                }

                // Instantiate Master Spike Plate Modal Acoustic Damping & Vibration Bench
                var dampPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Spike_Acoustic_Damping_Bench_3D.fbx");
                if (dampPrefab != null && GameObject.Find("Campus_Shop_Spike_Damping_Bench") == null)
                {
                    var db = PrefabUtility.InstantiatePrefab(dampPrefab, shopRoot.transform) as GameObject;
                    db.name = "Campus_Shop_Spike_Damping_Bench";
                    db.transform.localPosition = new Vector3(-6.2f, 0f, 15.0f);
                }

                // Instantiate Master Sprint Helmet & Cranial Aero Visor Fitting Booth
                var helmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Sprint_Helmet_Visor_Fitting_Booth_3D.fbx");
                if (helmPrefab != null && GameObject.Find("Campus_Shop_Helmet_Visor_Booth") == null)
                {
                    var hb = PrefabUtility.InstantiatePrefab(helmPrefab, shopRoot.transform) as GameObject;
                    hb.name = "Campus_Shop_Helmet_Visor_Booth";
                    hb.transform.localPosition = new Vector3(6.2f, 0f, 15.0f);
                }

                // Instantiate Master Spike Pin 200x Optical Shadowgraph Profilometer
                var profPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_SpikePin_Profilometer_Station_3D.fbx");
                if (profPrefab != null && GameObject.Find("Campus_Shop_Pin_Profilometer") == null)
                {
                    var ps = PrefabUtility.InstantiatePrefab(profPrefab, shopRoot.transform) as GameObject;
                    ps.name = "Campus_Shop_Pin_Profilometer";
                    ps.transform.localPosition = new Vector3(0f, 0f, 18.0f);
                }

                // Instantiate Master Cryogenic Hyper-Cold Insole Mold Freeze-Setting Station
                var cryoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Cryo_Insole_Mold_Freezer_3D.fbx");
                if (cryoPrefab != null && GameObject.Find("Campus_Shop_Cryo_Insole_Freezer") == null)
                {
                    var cf = PrefabUtility.InstantiatePrefab(cryoPrefab, shopRoot.transform) as GameObject;
                    cf.name = "Campus_Shop_Cryo_Insole_Freezer";
                    cf.transform.localPosition = new Vector3(-6.2f, 0f, 18.0f);
                }

                // Instantiate Master Olympic Golden Laurel Wreath Trophy Vault
                var laurelPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Golden_Laurel_Trophy_Vault_3D.fbx");
                if (laurelPrefab != null && GameObject.Find("Campus_Shop_Laurel_Trophy_Vault") == null)
                {
                    var lv = PrefabUtility.InstantiatePrefab(laurelPrefab, shopRoot.transform) as GameObject;
                    lv.name = "Campus_Shop_Laurel_Trophy_Vault";
                    lv.transform.localPosition = new Vector3(0f, 0f, 21.0f);
                }

                // Instantiate Master Robotic Smart Spike Lacing & BOA Dial Tensioner Rig
                var lacingPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Smart_Lacing_Tensioner_Rig_3D.fbx");
                if (lacingPrefab != null && GameObject.Find("Campus_Shop_Smart_Lacing_Rig") == null)
                {
                    var sl = PrefabUtility.InstantiatePrefab(lacingPrefab, shopRoot.transform) as GameObject;
                    sl.name = "Campus_Shop_Smart_Lacing_Rig";
                    sl.transform.localPosition = new Vector3(6.2f, 0f, 18.0f);
                }

                // Instantiate Master Supercritical CO2 Shoe Dry-Sterilizer Autoclave
                var co2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Supercritical_CO2_Sterilizer_3D.fbx");
                if (co2Prefab != null && GameObject.Find("Campus_Shop_scCO2_Sterilizer") == null)
                {
                    var sc = PrefabUtility.InstantiatePrefab(co2Prefab, shopRoot.transform) as GameObject;
                    sc.name = "Campus_Shop_scCO2_Sterilizer";
                    sc.transform.localPosition = new Vector3(-6.2f, 0f, 21.0f);
                }

                // Instantiate Master Diamond League Champions Ring & Gold Chronograph Vitrine
                var ringPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Chronograph_Ring_Vitrine_3D.fbx");
                if (ringPrefab != null && GameObject.Find("Campus_Shop_Gold_Ring_Vitrine") == null)
                {
                    var gr = PrefabUtility.InstantiatePrefab(ringPrefab, shopRoot.transform) as GameObject;
                    gr.name = "Campus_Shop_Gold_Ring_Vitrine";
                    gr.transform.localPosition = new Vector3(0f, 0f, 24.0f);
                }

                // Instantiate Master Spike Pin MoS2/PTFE Dry-Lube Micro-Coating Station
                var lubePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_SpikePin_DryLube_Station_3D.fbx");
                if (lubePrefab != null && GameObject.Find("Campus_Shop_DryLube_Station") == null)
                {
                    var dl = PrefabUtility.InstantiatePrefab(lubePrefab, shopRoot.transform) as GameObject;
                    dl.name = "Campus_Shop_DryLube_Station";
                    dl.transform.localPosition = new Vector3(6.2f, 0f, 21.0f);
                }

                // Instantiate Master Deep Vacuum Desiccation & Carbon Degassing Chamber
                var vacPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Vacuum_Degassing_Chamber_3D.fbx");
                if (vacPrefab != null && GameObject.Find("Campus_Shop_Vacuum_Degasser") == null)
                {
                    var vc = PrefabUtility.InstantiatePrefab(vacPrefab, shopRoot.transform) as GameObject;
                    vc.name = "Campus_Shop_Vacuum_Degasser";
                    vc.transform.localPosition = new Vector3(-6.2f, 0f, 24.0f);
                }

                // Instantiate Master World Record Athlete Autograph Signing Desk
                var deskPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Autograph_Signing_Desk_3D.fbx");
                if (deskPrefab != null && GameObject.Find("Campus_Shop_Autograph_Desk") == null)
                {
                    var ad = PrefabUtility.InstantiatePrefab(deskPrefab, shopRoot.transform) as GameObject;
                    ad.name = "Campus_Shop_Autograph_Desk";
                    ad.transform.localPosition = new Vector3(0f, 0f, 27.0f);
                }

                // Instantiate Master Modular Multi-Track Surface Grain Friction Stage
                var trackPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Track_Surface_Friction_Stage_3D.fbx");
                if (trackPrefab != null && GameObject.Find("Campus_Shop_Track_Friction_Stage") == null)
                {
                    var ts = PrefabUtility.InstantiatePrefab(trackPrefab, shopRoot.transform) as GameObject;
                    ts.name = "Campus_Shop_Track_Friction_Stage";
                    ts.transform.localPosition = new Vector3(6.2f, 0f, 24.0f);
                }

                // Instantiate Master Atmospheric Cold Plasma Surface Activation Chamber
                var plasmaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Plasma_Surface_Activation_Chamber_3D.fbx");
                if (plasmaPrefab != null && GameObject.Find("Campus_Shop_Plasma_Chamber") == null)
                {
                    var pc = PrefabUtility.InstantiatePrefab(plasmaPrefab, shopRoot.transform) as GameObject;
                    pc.name = "Campus_Shop_Plasma_Chamber";
                    pc.transform.localPosition = new Vector3(-6.2f, 0f, 27.0f);
                }

                // Instantiate Master Diamond League 24k Gold Electronic Starter Gun Vitrine
                var gunPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Golden_Starter_Gun_Vitrine_3D.fbx");
                if (gunPrefab != null && GameObject.Find("Campus_Shop_Gold_Gun_Vitrine") == null)
                {
                    var gv = PrefabUtility.InstantiatePrefab(gunPrefab, shopRoot.transform) as GameObject;
                    gv.name = "Campus_Shop_Gold_Gun_Vitrine";
                    gv.transform.localPosition = new Vector3(0f, 0f, 30.0f);
                }

                // Instantiate Master Automated Spike Pin Magnetic Sorting & De-burring Carousel
                var sortPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_SpikePin_Sorting_Carousel_3D.fbx");
                if (sortPrefab != null && GameObject.Find("Campus_Shop_Pin_Sorting_Carousel") == null)
                {
                    var sc = PrefabUtility.InstantiatePrefab(sortPrefab, shopRoot.transform) as GameObject;
                    sc.name = "Campus_Shop_Pin_Sorting_Carousel";
                    sc.transform.localPosition = new Vector3(6.2f, 0f, 27.0f);
                }

                // Instantiate Master Nanoporous Silica Aerogel Midsole Thermal Cryo-Barrier Chamber
                var aeroPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Aerogel_Insulation_Chamber_3D.fbx");
                if (aeroPrefab != null && GameObject.Find("Campus_Shop_Aerogel_Chamber") == null)
                {
                    var ac = PrefabUtility.InstantiatePrefab(aeroPrefab, shopRoot.transform) as GameObject;
                    ac.name = "Campus_Shop_Aerogel_Chamber";
                    ac.transform.localPosition = new Vector3(-6.2f, 0f, 30.0f);
                }

                // Instantiate Master 24k Solid Gold Olympic Relay Baton Trophy Vault
                var baton_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Relay_Baton_Trophy_Vault_3D.fbx");
                if (baton_2Prefab != null && GameObject.Find("Campus_Shop_Gold_Baton_Vault") == null)
                {
                    var gb = PrefabUtility.InstantiatePrefab(baton_2Prefab, shopRoot.transform) as GameObject;
                    gb.name = "Campus_Shop_Gold_Baton_Vault";
                    gb.transform.localPosition = new Vector3(0f, 0f, 33.0f);
                }

                // Instantiate Master Carbon Plate Acoustic Resonator Sonic Pitch Tuning Bench
                var sonicPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Plate_Sonic_Tuning_Bench_3D.fbx");
                if (sonicPrefab != null && GameObject.Find("Campus_Shop_Sonic_Tuning_Bench") == null)
                {
                    var sb = PrefabUtility.InstantiatePrefab(sonicPrefab, shopRoot.transform) as GameObject;
                    sb.name = "Campus_Shop_Sonic_Tuning_Bench";
                    sb.transform.localPosition = new Vector3(6.2f, 0f, 30.0f);
                }

                // Instantiate Master High-Voltage Electrostatic Upper Yarn Flocking Station
                var flockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Electrostatic_Flocking_Station_3D.fbx");
                if (flockPrefab != null && GameObject.Find("Campus_Shop_Flocking_Station") == null)
                {
                    var fs = PrefabUtility.InstantiatePrefab(flockPrefab, shopRoot.transform) as GameObject;
                    fs.name = "Campus_Shop_Flocking_Station";
                    fs.transform.localPosition = new Vector3(-6.2f, 0f, 33.0f);
                }

                // Instantiate Master Diamond League 24k Gold Olympic Starting Block Vitrine
                var block_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Starting_Block_Vitrine_3D.fbx");
                if (block_2Prefab != null && GameObject.Find("Campus_Shop_Gold_Block_Vitrine") == null)
                {
                    var gb = PrefabUtility.InstantiatePrefab(block_2Prefab, shopRoot.transform) as GameObject;
                    gb.name = "Campus_Shop_Gold_Block_Vitrine";
                    gb.transform.localPosition = new Vector3(0f, 0f, 36.0f);
                }

                // Instantiate Master High-Speed 12,000 RPM Diamond Spike Pin Honing Spindle
                var honePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Honing_Spindle_3D.fbx");
                if (honePrefab != null && GameObject.Find("Campus_Shop_Pin_Honing_Spindle") == null)
                {
                    var hs = PrefabUtility.InstantiatePrefab(honePrefab, shopRoot.transform) as GameObject;
                    hs.name = "Campus_Shop_Pin_Honing_Spindle";
                    hs.transform.localPosition = new Vector3(6.2f, 0f, 33.0f);
                }

                // Instantiate Master Magnetorheological Fluid Insole Damping Tuning Kiosk
                var mrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_MR_Fluid_Damping_Kiosk_3D.fbx");
                if (mrPrefab != null && GameObject.Find("Campus_Shop_MR_Fluid_Kiosk") == null)
                {
                    var mk = PrefabUtility.InstantiatePrefab(mrPrefab, shopRoot.transform) as GameObject;
                    mk.name = "Campus_Shop_MR_Fluid_Kiosk";
                    mk.transform.localPosition = new Vector3(-6.2f, 0f, 36.0f);
                }

                // Instantiate Master Diamond League 24k Gold Olympic 110m Hurdle Trophy Vault
                var hurdle_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Hurdle_Trophy_Vault_3D.fbx");
                if (hurdle_2Prefab != null && GameObject.Find("Campus_Shop_Gold_Hurdle_Vault") == null)
                {
                    var gh = PrefabUtility.InstantiatePrefab(hurdle_2Prefab, shopRoot.transform) as GameObject;
                    gh.name = "Campus_Shop_Gold_Hurdle_Vault";
                    gh.transform.localPosition = new Vector3(0f, 0f, 39.0f);
                }

                // Instantiate Master Dual-Telecentric Optical Thread Pitch Micrometer
                var microPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Telecentric_Micrometer_3D.fbx");
                if (microPrefab != null && GameObject.Find("Campus_Shop_Telecentric_Micrometer") == null)
                {
                    var tm = PrefabUtility.InstantiatePrefab(microPrefab, shopRoot.transform) as GameObject;
                    tm.name = "Campus_Shop_Telecentric_Micrometer";
                    tm.transform.localPosition = new Vector3(6.2f, 0f, 36.0f);
                }

                // Instantiate Master Carbon Fiber Thermoplastic Plate Remolding Station
                var remoldPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Thermoplastic_Plate_Remolder_3D.fbx");
                if (remoldPrefab != null && GameObject.Find("Campus_Shop_Plate_Remolder") == null)
                {
                    var pr = PrefabUtility.InstantiatePrefab(remoldPrefab, shopRoot.transform) as GameObject;
                    pr.name = "Campus_Shop_Plate_Remolder";
                    pr.transform.localPosition = new Vector3(-6.2f, 0f, 39.0f);
                }

                // Instantiate Master Diamond League 24k Gold High-Jump Crossbar Vitrine
                var crossPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_HighJump_Crossbar_Vitrine_3D.fbx");
                if (crossPrefab != null && GameObject.Find("Campus_Shop_Gold_Crossbar_Vitrine") == null)
                {
                    var gc = PrefabUtility.InstantiatePrefab(crossPrefab, shopRoot.transform) as GameObject;
                    gc.name = "Campus_Shop_Gold_Crossbar_Vitrine";
                    gc.transform.localPosition = new Vector3(0f, 0f, 42.0f);
                }

                // Instantiate Master Thermal Vacuum TiCN Spike Pin Sintering Station
                var sintPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Sintering_Station_3D.fbx");
                if (sintPrefab != null && GameObject.Find("Campus_Shop_Pin_Sintering_Station") == null)
                {
                    var ps = PrefabUtility.InstantiatePrefab(sintPrefab, shopRoot.transform) as GameObject;
                    ps.name = "Campus_Shop_Pin_Sintering_Station";
                    ps.transform.localPosition = new Vector3(6.2f, 0f, 39.0f);
                }

                // Instantiate Master Carbon Soleplate Immersion Ultrasonic Flaw Scanner
                var scan_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Ultrasonic_Flaw_Scanner_3D.fbx");
                if (scan_2Prefab != null && GameObject.Find("Campus_Shop_Flaw_Scanner") == null)
                {
                    var fs = PrefabUtility.InstantiatePrefab(scan_2Prefab, shopRoot.transform) as GameObject;
                    fs.name = "Campus_Shop_Flaw_Scanner";
                    fs.transform.localPosition = new Vector3(-6.2f, 0f, 42.0f);
                }

                // Instantiate Master Diamond League 24k Gold Discus & Shot Put Vitrine
                var throwsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Discus_Shotput_Vitrine_3D.fbx");
                if (throwsPrefab != null && GameObject.Find("Campus_Shop_Gold_Throws_Vitrine") == null)
                {
                    var gt = PrefabUtility.InstantiatePrefab(throwsPrefab, shopRoot.transform) as GameObject;
                    gt.name = "Campus_Shop_Gold_Throws_Vitrine";
                    gt.transform.localPosition = new Vector3(0f, 0f, 45.0f);
                }

                // Instantiate Master Spike Pin Telecentric Optical Shadowgraph Apex Projector
                var apexPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Apex_Projector_3D.fbx");
                if (apexPrefab != null && GameObject.Find("Campus_Shop_Apex_Projector") == null)
                {
                    var ap = PrefabUtility.InstantiatePrefab(apexPrefab, shopRoot.transform) as GameObject;
                    ap.name = "Campus_Shop_Apex_Projector";
                    ap.transform.localPosition = new Vector3(6.2f, 0f, 42.0f);
                }

                // Instantiate Master Superconducting MagLev Shoe Display Dais
                var magPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_MagLev_Shoe_Pedestal_3D.fbx");
                if (magPrefab != null && GameObject.Find("Campus_Shop_MagLev_Pedestal") == null)
                {
                    var mp = PrefabUtility.InstantiatePrefab(magPrefab, shopRoot.transform) as GameObject;
                    mp.name = "Campus_Shop_MagLev_Pedestal";
                    mp.transform.localPosition = new Vector3(-6.2f, 0f, 45.0f);
                }

                // Instantiate Master Diamond League 24k Gold Javelin & Takeoff Board Vitrine
                var javPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Javelin_JumpBoard_Vitrine_3D.fbx");
                if (javPrefab != null && GameObject.Find("Campus_Shop_Gold_Javelin_Vitrine") == null)
                {
                    var gj = PrefabUtility.InstantiatePrefab(javPrefab, shopRoot.transform) as GameObject;
                    gj.name = "Campus_Shop_Gold_Javelin_Vitrine";
                    gj.transform.localPosition = new Vector3(0f, 0f, 48.0f);
                }

                // Instantiate Master Robotic Pneumatic Torque Screwdriver Station
                var gun_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pneumatic_Torque_Gun_Station_3D.fbx");
                if (gun_2Prefab != null && GameObject.Find("Campus_Shop_Pneumatic_Gun_Station") == null)
                {
                    var pg = PrefabUtility.InstantiatePrefab(gun_2Prefab, shopRoot.transform) as GameObject;
                    pg.name = "Campus_Shop_Pneumatic_Gun_Station";
                    pg.transform.localPosition = new Vector3(6.2f, 0f, 45.0f);
                }

                // Instantiate Master Carbon Spike Soleplate Biaxial Tensile Fatigue Tester
                var fatPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Spike_Biaxial_Fatigue_Tester_3D.fbx");
                if (fatPrefab != null && GameObject.Find("Campus_Shop_Biaxial_Fatigue_Tester") == null)
                {
                    var ft = PrefabUtility.InstantiatePrefab(fatPrefab, shopRoot.transform) as GameObject;
                    ft.name = "Campus_Shop_Biaxial_Fatigue_Tester";
                    ft.transform.localPosition = new Vector3(-6.2f, 0f, 48.0f);
                }

                // Instantiate Master Diamond League 24k Gold Hammer & Throwing Circle Vitrine
                var hamPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_Hammer_Circle_Vitrine_3D.fbx");
                if (hamPrefab != null && GameObject.Find("Campus_Shop_Gold_Hammer_Vitrine") == null)
                {
                    var gh = PrefabUtility.InstantiatePrefab(hamPrefab, shopRoot.transform) as GameObject;
                    gh.name = "Campus_Shop_Gold_Hammer_Vitrine";
                    gh.transform.localPosition = new Vector3(0f, 0f, 51.0f);
                }

                // Instantiate Master Spike Pin 80kHz Ultrasonic Cavitation Cleaning Bath
                var cavPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Ultrasonic_Cavitation_Bath_3D.fbx");
                if (cavPrefab != null && GameObject.Find("Campus_Shop_Cavitation_Bath") == null)
                {
                    var cb = PrefabUtility.InstantiatePrefab(cavPrefab, shopRoot.transform) as GameObject;
                    cb.name = "Campus_Shop_Cavitation_Bath";
                    cb.transform.localPosition = new Vector3(6.2f, 0f, 48.0f);
                }

                // Instantiate Master Carbon Soleplate High-Voltage Electro-Adhesive Traction Rig
                var adhPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Electro_Adhesive_Traction_Rig_3D.fbx");
                if (adhPrefab != null && GameObject.Find("Campus_Shop_Electro_Adhesion_Rig") == null)
                {
                    var ar = PrefabUtility.InstantiatePrefab(adhPrefab, shopRoot.transform) as GameObject;
                    ar.name = "Campus_Shop_Electro_Adhesion_Rig";
                    ar.transform.localPosition = new Vector3(-6.2f, 0f, 51.0f);
                }

                // Instantiate Master Diamond League 24k Gold Pole Vault Uprights Vitrine
                var vltPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Gold_PoleVault_Uprights_Vitrine_3D.fbx");
                if (vltPrefab != null && GameObject.Find("Campus_Shop_Gold_Vault_Vitrine") == null)
                {
                    var gv = PrefabUtility.InstantiatePrefab(vltPrefab, shopRoot.transform) as GameObject;
                    gv.name = "Campus_Shop_Gold_Vault_Vitrine";
                    gv.transform.localPosition = new Vector3(0f, 0f, 54.0f);
                }

                // Instantiate Master Spike Pin Automatic Optical Packaging Dispenser
                var pkgPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Campus_Shop_Pin_Packaging_Dispenser_3D.fbx");
                if (pkgPrefab != null && GameObject.Find("Campus_Shop_Pin_Packaging_Dispenser") == null)
                {
                    var pd = PrefabUtility.InstantiatePrefab(pkgPrefab, shopRoot.transform) as GameObject;
                    pd.name = "Campus_Shop_Pin_Packaging_Dispenser";
                    pd.transform.localPosition = new Vector3(6.2f, 0f, 51.0f);
                }

                // Add retail, custom fitting, brand wall, gait analysis, nanocoat, laser, aero, flex, mirror, cryosiping, dispenser, wash, pole, baton, block, strobe, jump, hurdle, globe, damping, profilometer, cryomold, lacing, scco2, drylube, vacuum, track, plasma, pinsorting, aerogel, sonictuning, flocking, pinhoning, mrfluid, micrometer, remolder, sintering, flawscanner, apexprojector, maglev, torquegun, fatigue, cavitation, adhesion, and packaging engines
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreCustomerFlowEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreCustomerFlowEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreCustomFittingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreCustomFittingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreBrandWallDirectorEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreBrandWallDirectorEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreGaitAnalysisEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreGaitAnalysisEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreNanoCoatingThermalEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreNanoCoatingThermalEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreLaserEngravingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreLaserEngravingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreAeroSuitFittingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreAeroSuitFittingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSpikeFlexCalibratorEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSpikeFlexCalibratorEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSmartMirrorEyewearEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSmartMirrorEyewearEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreCryoSipingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreCryoSipingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSmartDispenserEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSmartDispenserEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSpikeCleaningEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSpikeCleaningEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePoleVaultRatingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePoleVaultRatingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreRelayBatonEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreRelayBatonEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreStartingBlockEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreStartingBlockEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreStrobeReactionEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreStrobeReactionEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreJumpTakeoffEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreJumpTakeoffEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreHurdleTippingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreHurdleTippingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreWorldTourGlobeEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreWorldTourGlobeEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSpikeAcousticDampingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSpikeAcousticDampingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinProfilometerEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinProfilometerEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreCryoInsoleMoldEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreCryoInsoleMoldEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSmartLacingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSmartLacingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSupercriticalCo2SterilizerEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSupercriticalCo2SterilizerEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreDryLubePinEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreDryLubePinEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreVacuumDegassingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreVacuumDegassingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreTrackGrainFrictionEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreTrackGrainFrictionEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePlasmaSurfaceEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePlasmaSurfaceEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinSortingCarouselEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinSortingCarouselEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreAerogelInsulationEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreAerogelInsulationEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePlateSonicTuningEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePlateSonicTuningEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreElectrostaticFlockingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreElectrostaticFlockingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinHoningEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinHoningEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreMRFluidDampingEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreMRFluidDampingEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreTelecentricMicrometerEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreTelecentricMicrometerEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreThermoplasticRemolderEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreThermoplasticRemolderEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinSinteringEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinSinteringEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreUltrasonicFlawScannerEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreUltrasonicFlawScannerEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinApexProjectorEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinApexProjectorEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreMagLevDisplayEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreMagLevDisplayEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePneumaticTorqueGunEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePneumaticTorqueGunEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreSpikeBiaxialFatigueEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreSpikeBiaxialFatigueEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinCavitationBathEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinCavitationBathEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStoreElectroAdhesionEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStoreElectroAdhesionEngine>();
                if (shopRoot.GetComponent<RunCyra.Economy.CampusStorePinPackagingDispenserEngine>() == null)
                    shopRoot.AddComponent<RunCyra.Economy.CampusStorePinPackagingDispenserEngine>();

                EditorSceneManager.MarkSceneDirty(shopScene);
                EditorSceneManager.SaveScene(shopScene);
            }

            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();

            Debug.Log("[CampusStoreVisualEnricher] ✅ Campus Pro-Shop upgraded to AAA Photorealism with Master 3D Flagship Boutique & Showcases!");
        }
    }
}
