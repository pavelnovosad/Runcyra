using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using RunCyra.VFX;
using RunCyra.Audio;
using RunCyra.Stadium;
using RunCyra.Athletes;
using RunCyra.UI;
using RunCyra.Biomechanics;
using RunCyra.Cinematics;
using RunCyra.Environment;
using RunCyra.Rendering;
using RunCyra.World;

namespace RunCyra.EditorTools
{
    /// <summary>
    /// Master 100% Photorealistic Stadium & Track Aesthetic Enricher.
    /// Builds full 8-lane IAAF Mondo Tartan track, start blocks for all lanes, hurdles,
    /// high jump and pole vault mats, long jump sand pit, LED ribbon boards,
    /// 4 floodlight towers, 3D animated spectators, and ACES post-processing.
    /// </summary>
    public static class StadiumFullAestheticEnricher
    {
        [MenuItem("RunCyra/✨ Enrich Stadium to AAA Photorealism (Full Apparatus)", false, -85)]
        public static void EnrichStadiumScene()
        {
            string scenePath = "Assets/Scenes/StadiumScene.unity";
            if (!File.Exists(scenePath)) return;

            var scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);

            // Clean legacy objects
            string[] purgeList = new string[] {
                "=== REALISM_STADIUM_ROOT ===", "StadiumRoot", "Environment", "Buildings", "Props", "WorldBridge", "GlobalGradingVolume"
            };
            foreach (var name in purgeList)
            {
                var obj = GameObject.Find(name);
                if (obj != null) Undo.DestroyObjectImmediate(obj);
            }

            var root = new GameObject("=== REALISM_STADIUM_ROOT ===");
            Undo.RegisterCreatedObjectUndo(root, "Create Stadium Master");

            // 1. Materials
            var tartanMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Materials/M_AnisotropicAthleticTartan.mat")
                ?? AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Track_Tartan_Pro.mat");
            var grassMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Field.mat");
            var concreteMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Concrete.mat");
            var metalMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Metal.mat");
            var whiteMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/White.mat");
            var sandMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/GeneratedWorldMaterials/Stone.mat");

            // 2. Main Stadium Architecture FBX
            var stadiumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athletics_Mega_Stadium_Master_AAA.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Solarpunk_Mega_Stadium_92k.fbx")
                ?? AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/TokyoOlympicStadium.fbx");
            if (stadiumPrefab != null)
            {
                var stadiumInstance = PrefabUtility.InstantiatePrefab(stadiumPrefab, root.transform) as GameObject;
                stadiumInstance.name = "Stadium_3D_Architecture";
                stadiumInstance.transform.localPosition = Vector3.zero;
            }

            // 3. Infield Lawn & 400m Tartan Track Surface
            var trackSurface = GameObject.CreatePrimitive(PrimitiveType.Plane);
            trackSurface.name = "IAAF_400m_Track_Surface";
            trackSurface.transform.SetParent(root.transform, false);
            trackSurface.transform.localPosition = new Vector3(0f, 0.01f, 0f);
            trackSurface.transform.localScale = new Vector3(18f, 1f, 11f);
            if (tartanMat != null) trackSurface.GetComponent<Renderer>().sharedMaterial = tartanMat;

            var infieldLawn = GameObject.CreatePrimitive(PrimitiveType.Plane);
            infieldLawn.name = "Infield_Athletics_Lawn";
            infieldLawn.transform.SetParent(root.transform, false);
            infieldLawn.transform.localPosition = new Vector3(0f, 0.015f, 0f);
            infieldLawn.transform.localScale = new Vector3(12f, 1f, 6.8f);
            if (grassMat != null) infieldLawn.GetComponent<Renderer>().sharedMaterial = grassMat;

            // 4. Start Blocks & 3D Athletes for Lanes 1 to 8
            var blocksGroup = new GameObject("Start_Blocks_and_Athletes_Lanes_1_to_8");
            blocksGroup.transform.SetParent(root.transform, false);
            var blocksPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Blocks_Olympic_Pro_Master.fbx") ??
                               AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Blocks_Gold.fbx");
            var mainAthletePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athlete_BioTwin_Anatomy_Master.fbx") ??
                                    AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athlete_Nike_Pro.fbx");
            var opponentPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athlete_BioTwin_Anatomy_Master.fbx") ??
                                 AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/AthleteFemale.fbx");

            for (int lane = 0; lane < 8; lane++)
            {
                float x = -30f + (lane * 1.22f);

                // Instantiate Blocks
                if (blocksPrefab != null)
                {
                    var block = PrefabUtility.InstantiatePrefab(blocksPrefab, blocksGroup.transform) as GameObject;
                    block.name = $"StartBlock_Lane_{lane + 1}";
                    block.transform.localPosition = new Vector3(x, 0.02f, -38f);
                    block.transform.localScale = Vector3.one;
                }

                // Instantiate 3D Athlete
                var athleteToSpawn = (lane == 3 && mainAthletePrefab != null) ? mainAthletePrefab : (opponentPrefab ?? mainAthletePrefab);
                if (athleteToSpawn != null)
                {
                    var athlete = PrefabUtility.InstantiatePrefab(athleteToSpawn, blocksGroup.transform) as GameObject;
                    athlete.name = (lane == 3) ? "Athlete_Player_Lane_4" : $"Athlete_Opponent_Lane_{lane + 1}";
                    athlete.transform.localPosition = new Vector3(x, 0.02f, -37.6f);
                    athlete.transform.localScale = Vector3.one;

                    // Add accessories if Player
                    if (lane == 3)
                    {
                        var shoesPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_BioTwin_CarbonRecoil_Master.fbx") ??
                                          AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Shoe_Cyber_ZeroG.fbx");
                        if (shoesPrefab != null)
                        {
                            var shoe = PrefabUtility.InstantiatePrefab(shoesPrefab, athlete.transform) as GameObject;
                            shoe.name = "Pro_BioTwin_Carbon_Sprint_Spikes";
                        }
                    }
                }
            }

            // 5. Infield Athletics Apparatus (Hurdles, High Jump, Pole Vault, Long Jump)
            var apparatusGroup = new GameObject("Infield_Athletics_Apparatus");
            apparatusGroup.transform.SetParent(root.transform, false);

            // High Jump Landing Mat & Crossbar (Master AAA)
            var hjPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/HighJump_Bed_Olympic_Master.fbx");
            if (hjPrefab != null)
            {
                var hjMat = PrefabUtility.InstantiatePrefab(hjPrefab, apparatusGroup.transform) as GameObject;
                hjMat.name = "HighJump_LandingBed_Master_AAA";
                hjMat.transform.localPosition = new Vector3(18f, 0.02f, 12f);
                hjMat.transform.localScale = Vector3.one;
            }

            // Pole Vault Landing Mat & Uprights (Master 3D)
            var pvPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PoleVault_Box_Uprights_Master_3D.fbx");
            if (pvPrefab != null)
            {
                var pv = PrefabUtility.InstantiatePrefab(pvPrefab, apparatusGroup.transform) as GameObject;
                pv.name = "PoleVault_Uprights_PlantingBox_Master";
                pv.transform.localPosition = new Vector3(-18f, 0.02f, -12f);
            }

            // Long Jump Take-Off Board & Laser Measurement Rail (Master 3D)
            var ljPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/LongJump_Laser_Board_3D.fbx");
            if (ljPrefab != null)
            {
                var lj = PrefabUtility.InstantiatePrefab(ljPrefab, apparatusGroup.transform) as GameObject;
                lj.name = "LongJump_Laser_Board_Master";
                lj.transform.localPosition = new Vector3(-24f, 0.02f, -8f);
            }

            // Autonomous Trackside Equipment Buggy Rover (Master 3D)
            var roverPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Equipment_Trolley_Rover_3D.fbx");
            if (roverPrefab != null)
            {
                var rover = PrefabUtility.InstantiatePrefab(roverPrefab, apparatusGroup.transform) as GameObject;
                rover.name = "Autonomous_Equipment_Buggy_Rover";
                rover.transform.localPosition = new Vector3(12f, 0.02f, -22f);
                rover.transform.rotation = Quaternion.Euler(0, 45f, 0);
            }

            // Olympic Victory Podium (Master AAA)
            var podiumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Podium_Olympic_Trophy_Pedestal.fbx") ??
                               AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Podium_Gold.fbx");
            if (podiumPrefab != null)
            {
                var podium = PrefabUtility.InstantiatePrefab(podiumPrefab, apparatusGroup.transform) as GameObject;
                podium.name = "Victory_Podium_Olympic_Master";
                podium.transform.localPosition = new Vector3(0f, 0.05f, 25f);
                podium.transform.localScale = Vector3.one * 1.2f;
            }

            // Master 360-Degree Halo OLED Jumbotron
            var jumboPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Jumbotron_Olympic_Halo_3D.fbx");
            if (jumboPrefab != null)
            {
                var jumbo = PrefabUtility.InstantiatePrefab(jumboPrefab, root.transform) as GameObject;
                jumbo.name = "OLED_Halo_Jumbotron_Central";
                jumbo.transform.localPosition = new Vector3(0f, 0f, 0f);
            }

            // Photo-Finish Line-Scan Towers (Infield & Outfield)
            var pfPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PhotoFinish_ScanTower_3D.fbx");
            if (pfPrefab != null)
            {
                var pf1 = PrefabUtility.InstantiatePrefab(pfPrefab, apparatusGroup.transform) as GameObject;
                pf1.name = "PhotoFinish_Camera_Tower_Infield";
                pf1.transform.localPosition = new Vector3(-28.5f, 0.02f, 42.0f);

                var pf2 = PrefabUtility.InstantiatePrefab(pfPrefab, apparatusGroup.transform) as GameObject;
                pf2.name = "PhotoFinish_Camera_Tower_Outfield";
                pf2.transform.localPosition = new Vector3(-41.5f, 0.02f, 42.0f);
                pf2.transform.rotation = Quaternion.Euler(0, 180f, 0);
            }

            // Olympic Flame Cauldron Tower
            var cauldronPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Flame_Cauldron_Tower_3D.fbx");
            if (cauldronPrefab != null)
            {
                var cauldron = PrefabUtility.InstantiatePrefab(cauldronPrefab, root.transform) as GameObject;
                cauldron.name = "Olympic_Flame_Cauldron_Monument";
                cauldron.transform.localPosition = new Vector3(0f, 0f, 135.0f);
            }

            // 4K Broadcast Spidercam & Rail Dolly
            var spiderPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Broadcast_Spidercam_and_RailDolly_3D.fbx");
            if (spiderPrefab != null)
            {
                var spider = PrefabUtility.InstantiatePrefab(spiderPrefab, root.transform) as GameObject;
                spider.name = "Broadcast_Spidercam_Suspended_Rig";
                spider.transform.localPosition = new Vector3(0f, 14.5f, 0f);
            }

            // Olympic Victory Ceremony Stage
            var stagePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Medal_Ceremony_Stage_3D.fbx");
            if (stagePrefab != null)
            {
                var stage = PrefabUtility.InstantiatePrefab(stagePrefab, root.transform) as GameObject;
                stage.name = "DiamondLeague_Medal_Stage_Central";
                stage.transform.localPosition = new Vector3(0f, 0.02f, 25.0f);
            }

            // Steeplechase Water Jump Barrier & Basin (Master 3D)
            var steeplePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Steeplechase_WaterJump_Master_3D.fbx");
            if (steeplePrefab != null)
            {
                var steeple = PrefabUtility.InstantiatePrefab(steeplePrefab, apparatusGroup.transform) as GameObject;
                steeple.name = "Steeplechase_Water_Jump_Complex";
                steeple.transform.localPosition = new Vector3(28.5f, 0.02f, -18.0f);
            }

            // Ultrasonic Wind Gauge Anemometer Mast (Master 3D)
            var windPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Ultrasonic_WindGauge_Mast_3D.fbx");
            if (windPrefab != null)
            {
                var wind = PrefabUtility.InstantiatePrefab(windPrefab, apparatusGroup.transform) as GameObject;
                wind.name = "Ultrasonic_Wind_Gauge_50m_Mast";
                wind.transform.localPosition = new Vector3(-28.0f, 0.02f, 0.0f);
            }

            // Mixed Zone Media Interview Wall (Master 3D)
            var mediaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Media_Interview_Backdrop_3D.fbx");
            if (mediaPrefab != null)
            {
                var media = PrefabUtility.InstantiatePrefab(mediaPrefab, root.transform) as GameObject;
                media.name = "MixedZone_Sponsor_Interview_Wall";
                media.transform.localPosition = new Vector3(-55.0f, 0.02f, 55.0f);
                media.transform.rotation = Quaternion.Euler(0, 45f, 0);
            }

            // Call Room Pre-Race Entrance Tunnel (Master 3D)
            var tunnelPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/CallRoom_Athlete_Tunnel_3D.fbx");
            if (tunnelPrefab != null)
            {
                var tunnel = PrefabUtility.InstantiatePrefab(tunnelPrefab, root.transform) as GameObject;
                tunnel.name = "CallRoom_Athlete_Walkout_Tunnel";
                tunnel.transform.localPosition = new Vector3(-45.0f, 0.02f, -48.0f);
                tunnel.transform.rotation = Quaternion.Euler(0, 35f, 0);
            }

            // Throwing Safety Protective Cage & Net (Master 3D)
            var cagePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Throwing_Safety_Cage_Net_3D.fbx");
            if (cagePrefab != null)
            {
                var cage = PrefabUtility.InstantiatePrefab(cagePrefab, apparatusGroup.transform) as GameObject;
                cage.name = "Hammer_Discus_Safety_Cage_Complex";
                cage.transform.localPosition = new Vector3(25.0f, 0.02f, 22.0f);
            }

            // Draped Silk Victory Lap National Flag (Master 3D)
            var flagPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_National_Flag_Silk_3D.fbx");
            if (flagPrefab != null)
            {
                var flag = PrefabUtility.InstantiatePrefab(flagPrefab, root.transform) as GameObject;
                flag.name = "Olympic_Victory_Silk_Flag_Gold";
                flag.transform.localPosition = new Vector3(0f, 0.05f, 26.5f);
            }

            // Liquid Nitrogen -140°C Cryo Recovery Pod (Master 3D)
            var cryoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/CryoPod_Recovery_Chamber_3D.fbx");
            if (cryoPrefab != null)
            {
                var cryo = PrefabUtility.InstantiatePrefab(cryoPrefab, root.transform) as GameObject;
                cryo.name = "Cryo_Recovery_Pod_Chamber";
                cryo.transform.localPosition = new Vector3(-48.0f, 0.02f, 38.0f);
            }

            // Olympic Gold/Silver/Bronze Medals Set (Master 3D)
            var medalsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Medals_Set_3D.fbx");
            if (medalsPrefab != null)
            {
                var medals = PrefabUtility.InstantiatePrefab(medalsPrefab, apparatusGroup.transform) as GameObject;
                medals.name = "Olympic_Medals_Presentation_Cushion";
                medals.transform.localPosition = new Vector3(0f, 0.85f, 24.2f);
            }

            // 4K Broadcast Filming Drone Swarm (Master 3D)
            var dronePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Drone_Broadcast_Swarm_3D.fbx");
            if (dronePrefab != null)
            {
                var drone1 = PrefabUtility.InstantiatePrefab(dronePrefab, root.transform) as GameObject;
                drone1.name = "Broadcast_Quadcopter_Drone_Curve_East";
                drone1.transform.localPosition = new Vector3(45.0f, 18.0f, 0.0f);

                var drone2 = PrefabUtility.InstantiatePrefab(dronePrefab, root.transform) as GameObject;
                drone2.name = "Broadcast_Quadcopter_Drone_Straight_West";
                drone2.transform.localPosition = new Vector3(-45.0f, 16.0f, 0.0f);
            }

            // Laboratory Dual-Belt High-Speed Instrumented Force-Plate Treadmill with Mocap Gantry (Master 3D)
            var mocapPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Instrumented_ForcePlate_Treadmill_Rig_3D.fbx");
            if (mocapPrefab != null)
            {
                var mocap = PrefabUtility.InstantiatePrefab(mocapPrefab, root.transform) as GameObject;
                mocap.name = "Laboratory_Instrumented_ForcePlate_Treadmill";
                mocap.transform.localPosition = new Vector3(-52.0f, 0.02f, 15.0f);
                mocap.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Multi-Joint Isokinetic Biodex Dynamometer Strength Chair (Master 3D)
            var isokineticPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Isokinetic_Biodex_Dynamometer_Chair_3D.fbx");
            if (isokineticPrefab != null)
            {
                var isokineticObj = PrefabUtility.InstantiatePrefab(isokineticPrefab, root.transform) as GameObject;
                isokineticObj.name = "Laboratory_Biodex_Isokinetic_Dynamometer";
                isokineticObj.transform.localPosition = new Vector3(-55.0f, 0.02f, 8.0f);
                isokineticObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Metabolic Breath-by-Breath Spiroergometry Gas Analysis Cart (Master 3D)
            var spiroCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Metabolic_Spiroergometry_Cart_Rig_3D.fbx");
            if (spiroCartPrefab != null)
            {
                var spiroObj = PrefabUtility.InstantiatePrefab(spiroCartPrefab, root.transform) as GameObject;
                spiroObj.name = "Laboratory_Metabolic_Spiroergometry_Cart";
                spiroObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 18.0f);
            }

            // Laboratory Dual-Chamber Whole-Body -160°C Cryotherapy Nitrogen Recovery Unit (Master 3D)
            var cryo_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_DualChamber_CryoRecovery_Unit_3D.fbx");
            if (cryo_2Prefab != null)
            {
                var cryoObj = PrefabUtility.InstantiatePrefab(cryo_2Prefab, root.transform) as GameObject;
                cryoObj.name = "Laboratory_DualChamber_Cryo_Unit";
                cryoObj.transform.localPosition = new Vector3(-56.0f, 0.02f, -8.0f);
                cryoObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Wireless 16-Channel 4000Hz Surface EMG Inductive Charging Dock Rig (Master 3D)
            var emgDockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Wireless_EMG_Telemetry_Dock_Rig_3D.fbx");
            if (emgDockPrefab != null)
            {
                var emgObj = PrefabUtility.InstantiatePrefab(emgDockPrefab, root.transform) as GameObject;
                emgObj.name = "Laboratory_Wireless_EMG_Dock";
                emgObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 12.0f);
            }

            // Laboratory Counter-Current Hydrodynamic Flume Recovery & Active Rehab Pool (Master 3D)
            var flumePoolPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Hydrodynamic_Flume_Current_Pool_3D.fbx");
            if (flumePoolPrefab != null)
            {
                var poolObj = PrefabUtility.InstantiatePrefab(flumePoolPrefab, root.transform) as GameObject;
                poolObj.name = "Laboratory_Hydrodynamic_Flume_Pool";
                poolObj.transform.localPosition = new Vector3(-60.0f, 0.02f, 22.0f);
                poolObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Fan-Beam Dual-Energy X-ray Absorptiometry (DEXA) Body Composition Scanner Bed (Master 3D)
            var dexaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_DEXA_BodyComposition_Scanner_3D.fbx");
            if (dexaPrefab != null)
            {
                var dexaObj = PrefabUtility.InstantiatePrefab(dexaPrefab, root.transform) as GameObject;
                dexaObj.name = "Laboratory_DEXA_Scanner_Bed";
                dexaObj.transform.localPosition = new Vector3(-58.0f, 0.02f, 0.0f);
                dexaObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Wireless Near-Infrared Muscle Oxygenation Spectroscopy (NIRS) Optode Charging Dock (Master 3D)
            var nirsDockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_NIRS_Muscle_Oxygenation_Dock_3D.fbx");
            if (nirsDockPrefab != null)
            {
                var nirsObj = PrefabUtility.InstantiatePrefab(nirsDockPrefab, root.transform) as GameObject;
                nirsObj.name = "Laboratory_NIRS_Optode_Dock";
                nirsObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 6.0f);
            }

            // Laboratory Capillary Micro-Blood Lactate Enzymatic Biosensor & Centrifuge Workstation Bench (Master 3D)
            var lactateBenchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_MicroBlood_Lactate_Analyzer_Bench_3D.fbx");
            if (lactateBenchPrefab != null)
            {
                var lacObj = PrefabUtility.InstantiatePrefab(lactateBenchPrefab, root.transform) as GameObject;
                lacObj.name = "Laboratory_MicroBlood_Lactate_Bench";
                lacObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 0.0f);
            }

            // Laboratory Normobaric / Hypobaric Altitude Environmental Simulation Climate Chamber (Master 3D)
            var altitudePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Altitude_Environmental_Climate_Chamber_3D.fbx");
            if (altitudePrefab != null)
            {
                var altObj = PrefabUtility.InstantiatePrefab(altitudePrefab, root.transform) as GameObject;
                altObj.name = "Laboratory_Altitude_Climate_Chamber";
                altObj.transform.localPosition = new Vector3(-62.0f, 0.02f, -8.0f);
                altObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Robotic Transcranial Magnetic Stimulation (TMS) Motor Cortex Mapping Chair (Master 3D)
            var tmsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Robotic_TMS_MotorCortex_Mapping_Chair_3D.fbx");
            if (tmsPrefab != null)
            {
                var tmsObj = PrefabUtility.InstantiatePrefab(tmsPrefab, root.transform) as GameObject;
                tmsObj.name = "Laboratory_Robotic_TMS_Mapping_Chair";
                tmsObj.transform.localPosition = new Vector3(-58.0f, 0.02f, 12.0f);
                tmsObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Diagnostic Musculoskeletal Ultrasound & Shear-Wave Elastography Cart (Master 3D)
            var usCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Musculoskeletal_Ultrasound_Cart_3D.fbx");
            if (usCartPrefab != null)
            {
                var usObj = PrefabUtility.InstantiatePrefab(usCartPrefab, root.transform) as GameObject;
                usObj.name = "Laboratory_Musculoskeletal_Ultrasound_Cart";
                usObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -6.0f);
            }

            // Laboratory Dynamic 500Hz Footscan Runway & Direct-Carbon SLS Insole 3D Printing Workstation (Master 3D)
            var footscanPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Footscan_Laser_Printing_Workstation_3D.fbx");
            if (footscanPrefab != null)
            {
                var footObj = PrefabUtility.InstantiatePrefab(footscanPrefab, root.transform) as GameObject;
                footObj.name = "Laboratory_Footscan_3D_Insole_Workstation";
                footObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -16.0f);
                footObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory 64-Channel Gold Dry-Electrode High-Density EEG Brainwave Neural Focus Dock (Master 3D)
            var eegDockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_64Channel_EEG_Neural_Dock_3D.fbx");
            if (eegDockPrefab != null)
            {
                var eegObj = PrefabUtility.InstantiatePrefab(eegDockPrefab, root.transform) as GameObject;
                eegObj.name = "Laboratory_64Channel_EEG_Neural_Dock";
                eegObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -12.0f);
            }

            // Laboratory Full-Body 2.5 ATA Monoplace Hyperbaric Oxygen Therapy (HBOT) Chamber (Master 3D)
            var hbotPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Hyperbaric_Oxygen_HBOT_Chamber_3D.fbx");
            if (hbotPrefab != null)
            {
                var hbotObj = PrefabUtility.InstantiatePrefab(hbotPrefab, root.transform) as GameObject;
                hbotObj.name = "Laboratory_Hyperbaric_HBOT_Chamber";
                hbotObj.transform.localPosition = new Vector3(-62.0f, 0.02f, 16.0f);
                hbotObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Tensiomyography (TMG) Radial Muscle Belly Twitch & Contractility Workstation (Master 3D)
            var tmgPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Tensiomyography_TMG_Workstation_3D.fbx");
            if (tmgPrefab != null)
            {
                var tmgObj = PrefabUtility.InstantiatePrefab(tmgPrefab, root.transform) as GameObject;
                tmgObj.name = "Laboratory_TMG_Workstation";
                tmgObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -18.0f);
            }

            // Laboratory 32-Camera Structured-Light 3D Anthropometric Body Mesh Scanner Booth (Master 3D)
            var anthroPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_3D_Optical_Anthropometry_Scanner_Booth_3D.fbx");
            if (anthroPrefab != null)
            {
                var anthroObj = PrefabUtility.InstantiatePrefab(anthroPrefab, root.transform) as GameObject;
                anthroObj.name = "Laboratory_3D_Anthropometry_Booth";
                anthroObj.transform.localPosition = new Vector3(-64.0f, 0.02f, 0.0f);
            }

            // Laboratory 1.5 Tesla Extremity Dynamic Cine-MRI & Tendon Elastography Pod (Master 3D)
            var mriPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Cine_MRI_Extremity_Scanner_Pod_3D.fbx");
            if (mriPrefab != null)
            {
                var mriObj = PrefabUtility.InstantiatePrefab(mriPrefab, root.transform) as GameObject;
                mriObj.name = "Laboratory_Extremity_Cine_MRI_Pod";
                mriObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -16.0f);
                mriObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Dynavision 64-Target Saccadic Eye-Tracking Reaction Light Wall (Master 3D)
            var lightWallPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Dynavision_EyeTracking_LightWall_3D.fbx");
            if (lightWallPrefab != null)
            {
                var lightObj = PrefabUtility.InstantiatePrefab(lightWallPrefab, root.transform) as GameObject;
                lightObj.name = "Laboratory_Dynavision_Reaction_Wall";
                lightObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -24.0f);
            }

            // Laboratory Autonomic Heart Rate Variability (HRV) & Impedance Cardiography (ICG) Cart (Master 3D)
            var hrvCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_HRV_Hemodynamics_ICG_Cart_3D.fbx");
            if (hrvCartPrefab != null)
            {
                var hrvObj = PrefabUtility.InstantiatePrefab(hrvCartPrefab, root.transform) as GameObject;
                hrvObj.name = "Laboratory_HRV_Hemodynamics_Cart";
                hrvObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 24.0f);
            }

            // Laboratory Motorized Carbon Spike Plate 3-Point Flexural Bending & Proof Rig (Master 3D)
            var bendingRigPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_SpikePlate_Bending_Tension_Rig_3D.fbx");
            if (bendingRigPrefab != null)
            {
                var bendObj = PrefabUtility.InstantiatePrefab(bendingRigPrefab, root.transform) as GameObject;
                bendObj.name = "Laboratory_SpikePlate_Bending_Rig";
                bendObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 30.0f);
            }

            // Laboratory Respiratory Face Mask Manifold & Ultrasonic Leak-Check Calibration Station (Master 3D)
            var maskStationPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Respiratory_Mask_Manifold_Station_3D.fbx");
            if (maskStationPrefab != null)
            {
                var maskObj = PrefabUtility.InstantiatePrefab(maskStationPrefab, root.transform) as GameObject;
                maskObj.name = "Laboratory_Mask_Manifold_Station";
                maskObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 36.0f);
            }

            // Laboratory Digital Plantar Arch Silicone Vacuum Imprint & Carbon Thermoforming Stand (Master 3D)
            var thermoStandPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Plantar_Arch_Thermoforming_Stand_3D.fbx");
            if (thermoStandPrefab != null)
            {
                var thermoObj = PrefabUtility.InstantiatePrefab(thermoStandPrefab, root.transform) as GameObject;
                thermoObj.name = "Laboratory_Arch_Thermoforming_Stand";
                thermoObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -22.0f);
                thermoObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory 32-Channel Intramuscular Fine-Wire Needle EMG Signal Acquisition Tower (Master 3D)
            var fineWirePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Intramuscular_FineWire_EMG_Console_3D.fbx");
            if (fineWirePrefab != null)
            {
                var wireObj = PrefabUtility.InstantiatePrefab(fineWirePrefab, root.transform) as GameObject;
                wireObj.name = "Laboratory_Intramuscular_FineWire_Console";
                wireObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -30.0f);
            }

            // Laboratory Footwear & Textile Boundary-Layer Aerodynamic Laminar Wind-Tunnel Rig (Master 3D)
            var windTunnelPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Footwear_WindTunnel_Aerodynamic_Rig_3D.fbx");
            if (windTunnelPrefab != null)
            {
                var windObj = PrefabUtility.InstantiatePrefab(windTunnelPrefab, root.transform) as GameObject;
                windObj.name = "Laboratory_Footwear_Wind_Tunnel";
                windObj.transform.localPosition = new Vector3(-64.0f, 0.02f, 26.0f);
                windObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory -196°C Liquid Nitrogen Automated Biobank Sample Storage Dewar Station (Master 3D)
            var dewarPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_LiquidNitrogen_BioSample_Dewar_Station_3D.fbx");
            if (dewarPrefab != null)
            {
                var dewarObj = PrefabUtility.InstantiatePrefab(dewarPrefab, root.transform) as GameObject;
                dewarObj.name = "Laboratory_LN2_Biobank_Dewar";
                dewarObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -36.0f);
            }

            // Laboratory Focused Extracorporeal Shockwave Therapy & Fascial Remodeling Console (Master 3D)
            var shockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Percutaneous_Fascial_Shockwave_Console_3D.fbx");
            if (shockPrefab != null)
            {
                var shockObj = PrefabUtility.InstantiatePrefab(shockPrefab, root.transform) as GameObject;
                shockObj.name = "Laboratory_Fascial_Shockwave_Console";
                shockObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -42.0f);
            }

            // Laboratory Microvascular Laser Doppler Perfusion Imaging (LDPI) Mobile Cart (Master 3D)
            var dopplerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Microvascular_Laser_Doppler_Scanner_3D.fbx");
            if (dopplerPrefab != null)
            {
                var dopObj = PrefabUtility.InstantiatePrefab(dopplerPrefab, root.transform) as GameObject;
                dopObj.name = "Laboratory_Laser_Doppler_Scanner";
                dopObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 42.0f);
            }

            // Laboratory Dynamic 20° Multiaxial Biodex Balance System SD Platform (Master 3D)
            var balancePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Biodex_Balance_SD_Platform_3D.fbx");
            if (balancePrefab != null)
            {
                var balObj = PrefabUtility.InstantiatePrefab(balancePrefab, root.transform) as GameObject;
                balObj.name = "Laboratory_Biodex_Balance_SD_Platform";
                balObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -28.0f);
                balObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Capillary Blood Freeze-Point Micro-Osmometer & Refractometer Hydration Bench (Master 3D)
            var osmoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Capillary_Osmolality_Hydration_Bench_3D.fbx");
            if (osmoPrefab != null)
            {
                var osmoObj = PrefabUtility.InstantiatePrefab(osmoPrefab, root.transform) as GameObject;
                osmoObj.name = "Laboratory_Osmolality_Hydration_Bench";
                osmoObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -48.0f);
            }

            // Laboratory Footwear Heel-Drop Laser Profilometer & 3D Carbon Midsole FEA Holographic Bench (Master 3D)
            var feaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Shoe_FEA_Laser_Profilometer_Bench_3D.fbx");
            if (feaPrefab != null)
            {
                var feaObj = PrefabUtility.InstantiatePrefab(feaPrefab, root.transform) as GameObject;
                feaObj.name = "Laboratory_Shoe_FEA_Profilometer_Bench";
                feaObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 48.0f);
            }

            // Laboratory Ultrasound-Guided Cryo-Analgesia & Tendon Hydrodissection Mobile Cart (Master 3D)
            var cryoAnPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_CryoAnalgesia_Hydrodissection_Cart_3D.fbx");
            if (cryoAnPrefab != null)
            {
                var cryoAnObj = PrefabUtility.InstantiatePrefab(cryoAnPrefab, root.transform) as GameObject;
                cryoAnObj.name = "Laboratory_CryoAnalgesia_Cart";
                cryoAnObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -54.0f);
            }

            // Laboratory Wireless 12-Lead Stress ECG Telemetry & Biphasic Defibrillator Crash Cart (Master 3D)
            var ecgCrashPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Stress_ECG_Defibrillator_Crash_Cart_3D.fbx");
            if (ecgCrashPrefab != null)
            {
                var ecgObj = PrefabUtility.InstantiatePrefab(ecgCrashPrefab, root.transform) as GameObject;
                ecgObj.name = "Laboratory_Stress_ECG_Crash_Cart";
                ecgObj.transform.localPosition = new Vector3(-62.0f, 0.02f, -34.0f);
            }

            // Laboratory Continuous Glucose Monitoring (CGM) & Interstitial Lactate Biosensor Dock (Master 3D)
            var cgmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_CGM_Lactate_Biosensor_Dock_3D.fbx");
            if (cgmPrefab != null)
            {
                var cgmObj = PrefabUtility.InstantiatePrefab(cgmPrefab, root.transform) as GameObject;
                cgmObj.name = "Laboratory_CGM_Biosensor_Dock";
                cgmObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 54.0f);
            }

            // Laboratory Percutaneous High-Resolution Near-Infrared Vascular Illuminator Stand (Master 3D)
            var nirStandPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Vascular_NIR_Illuminator_Stand_3D.fbx");
            if (nirStandPrefab != null)
            {
                var nirObj = PrefabUtility.InstantiatePrefab(nirStandPrefab, root.transform) as GameObject;
                nirObj.name = "Laboratory_Vascular_NIR_Illuminator_Stand";
                nirObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -60.0f);
            }

            // Laboratory 8-Chamber Sequential Pneumatic Compression & Chilled-Water Recovery Lounge (Master 3D)
            var compPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Pneumatic_CryoCompression_Station_3D.fbx");
            if (compPrefab != null)
            {
                var compObj = PrefabUtility.InstantiatePrefab(compPrefab, root.transform) as GameObject;
                compObj.name = "Laboratory_Pneumatic_CryoCompression_Station";
                compObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -34.0f);
                compObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Dual-Wavelength (660nm/850nm) Photobiomodulation (PBM) LED Recovery Bed Capsule (Master 3D)
            var pbmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Photobiomodulation_LED_Bed_Capsule_3D.fbx");
            if (pbmPrefab != null)
            {
                var pbmObj = PrefabUtility.InstantiatePrefab(pbmPrefab, root.transform) as GameObject;
                pbmObj.name = "Laboratory_PBM_Light_Bed_Capsule";
                pbmObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -42.0f);
                pbmObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Point-of-Care Capillary Testosterone & Cortisol Immunoassay Analyzer Workbench (Master 3D)
            var hormPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Hormonal_Immunoassay_Bench_3D.fbx");
            if (hormPrefab != null)
            {
                var hormObj = PrefabUtility.InstantiatePrefab(hormPrefab, root.transform) as GameObject;
                hormObj.name = "Laboratory_Hormonal_Immunoassay_Bench";
                hormObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 60.0f);
            }

            // Laboratory Autologous Leukocyte-Poor Platelet-Rich Plasma (PRP) Centrifuge Station (Master 3D)
            var prpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_PRP_Centrifuge_Preparation_Station_3D.fbx");
            if (prpPrefab != null)
            {
                var prpObj = PrefabUtility.InstantiatePrefab(prpPrefab, root.transform) as GameObject;
                prpObj.name = "Laboratory_PRP_Centrifuge_Station";
                prpObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -66.0f);
            }

            // Laboratory Dual Piezoelectric Jump Mat & Optojump Infrared Optical Bar Rig (Master 3D)
            var jumpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Kistler_JumpMat_Optojump_Rig_3D.fbx");
            if (jumpPrefab != null)
            {
                var jumpObj = PrefabUtility.InstantiatePrefab(jumpPrefab, root.transform) as GameObject;
                jumpObj.name = "Laboratory_Kistler_JumpMat_Rig";
                jumpObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -40.0f);
                jumpObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Cooled Radiometric FLIR Infrared Thermography Overhead Gantry (Master 3D)
            var flirPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_FLIR_Thermal_Thermography_Gantry_3D.fbx");
            if (flirPrefab != null)
            {
                var flirObj = PrefabUtility.InstantiatePrefab(flirPrefab, root.transform) as GameObject;
                flirObj.name = "Laboratory_FLIR_Thermal_Gantry";
                flirObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -48.0f);
                flirObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory High-Frequency Percussive Myofascial Vibration Therapy Workstation (Master 3D)
            var vibPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Myofascial_Vibration_Therapy_Bench_3D.fbx");
            if (vibPrefab != null)
            {
                var vibObj = PrefabUtility.InstantiatePrefab(vibPrefab, root.transform) as GameObject;
                vibObj.name = "Laboratory_Myofascial_Vibration_Bench";
                vibObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -72.0f);
            }

            // Laboratory Contact Acoustic Mechanomyography (MMG) & Electromechanical Delay Cart (Master 3D)
            var mmgPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Mechanomyography_MMG_Acoustic_Cart_3D.fbx");
            if (mmgPrefab != null)
            {
                var mmgObj = PrefabUtility.InstantiatePrefab(mmgPrefab, root.transform) as GameObject;
                mmgObj.name = "Laboratory_MMG_Acoustic_Cart";
                mmgObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 66.0f);
            }

            // Laboratory Extremity 3.0 Tesla Phosphorus-31 (31P) NMR Phosphocreatine Spectrometer Pod (Master 3D)
            var nmrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Metabolic_NMR_Spectrometer_Pod_3D.fbx");
            if (nmrPrefab != null)
            {
                var nmrObj = PrefabUtility.InstantiatePrefab(nmrPrefab, root.transform) as GameObject;
                nmrObj.name = "Laboratory_31P_NMR_Spectrometer_Pod";
                nmrObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -54.0f);
                nmrObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Far-Infrared (FIR) Mineral Tourmaline/Jade Thermal Detoxification Sauna Pod (Master 3D)
            var saunaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_FarInfrared_Mineral_Sauna_Pod_3D.fbx");
            if (saunaPrefab != null)
            {
                var saunaObj = PrefabUtility.InstantiatePrefab(saunaPrefab, root.transform) as GameObject;
                saunaObj.name = "Laboratory_FIR_Mineral_Sauna_Pod";
                saunaObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -60.0f);
                saunaObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Deep-Learning Markerless 3D Video Mocap Multi-GPU Server Rack (Master 3D)
            var rackPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Markerless_Mocap_AI_Server_Rack_3D.fbx");
            if (rackPrefab != null)
            {
                var rackObj = PrefabUtility.InstantiatePrefab(rackPrefab, root.transform) as GameObject;
                rackObj.name = "Laboratory_AI_Mocap_Server_Rack";
                rackObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 72.0f);
            }

            // Laboratory Ultrasound Shear Wave Elastography (SWE) Young's Modulus Console (Master 3D)
            var swePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_ShearWave_Elastography_SWE_Console_3D.fbx");
            if (swePrefab != null)
            {
                var sweObj = PrefabUtility.InstantiatePrefab(swePrefab, root.transform) as GameObject;
                sweObj.name = "Laboratory_SWE_Ultrasound_Console";
                sweObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -78.0f);
            }

            // Laboratory Powered Robotic Carbon Exoskeleton Sprint Over-Speed Gantry Rig (Master 3D)
            var exoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Robotic_Exoskeleton_Gantry_Rig_3D.fbx");
            if (exoPrefab != null)
            {
                var exoObj = PrefabUtility.InstantiatePrefab(exoPrefab, root.transform) as GameObject;
                exoObj.name = "Laboratory_Robotic_Exoskeleton_Rig";
                exoObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -46.0f);
                exoObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Lower-Body Negative Pressure (LBNP) Aerospace Cardiovascular Baroreflex Chamber (Master 3D)
            var lbnpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_LBNP_Cardiovascular_Chamber_3D.fbx");
            if (lbnpPrefab != null)
            {
                var lbnpObj = PrefabUtility.InstantiatePrefab(lbnpPrefab, root.transform) as GameObject;
                lbnpObj.name = "Laboratory_LBNP_Cardiovascular_Chamber";
                lbnpObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -66.0f);
                lbnpObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Ultrafast Contrast-Enhanced Ultrasound (CEUS) Microvascular Perfusion Cart (Master 3D)
            var ceusPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_CEUS_Contrast_Ultrasound_Cart_3D.fbx");
            if (ceusPrefab != null)
            {
                var ceusObj = PrefabUtility.InstantiatePrefab(ceusPrefab, root.transform) as GameObject;
                ceusObj.name = "Laboratory_CEUS_Ultrasound_Cart";
                ceusObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 78.0f);
            }

            // Laboratory Point-of-Care Capillary Genetic ACTN3 & ACE Micro-PCR Thermal Cycler Bench (Master 3D)
            var pcrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Genetic_SNP_MicroPCR_Bench_3D.fbx");
            if (pcrPrefab != null)
            {
                var pcrObj = PrefabUtility.InstantiatePrefab(pcrPrefab, root.transform) as GameObject;
                pcrObj.name = "Laboratory_Genetic_PCR_Bench";
                pcrObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -84.0f);
            }

            // Laboratory Phase-Change Material (14°C PCM) Pre-Cooling Vest & Cranial Halo Recharge Dock (Master 3D)
            var coolPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_PhaseChange_Cooling_Dock_3D.fbx");
            if (coolPrefab != null)
            {
                var coolObj = PrefabUtility.InstantiatePrefab(coolPrefab, root.transform) as GameObject;
                coolObj.name = "Laboratory_PCM_Cooling_Dock";
                coolObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 84.0f);
            }

            // Laboratory Multi-Frequency Bioimpedance Spectroscopy (BIS) Cole-Cole Fluid Shift Cart (Master 3D)
            var bisPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Bioimpedance_BIS_Spectroscopy_Cart_3D.fbx");
            if (bisPrefab != null)
            {
                var bisObj = PrefabUtility.InstantiatePrefab(bisPrefab, root.transform) as GameObject;
                bisObj.name = "Laboratory_BIS_Spectroscopy_Cart";
                bisObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -90.0f);
            }

            // Laboratory Laser Ektacytometry & Red Blood Cell Shear Deformability Analyzer Bench (Master 3D)
            var ektaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Ektacytometry_Deformability_Bench_3D.fbx");
            if (ektaPrefab != null)
            {
                var ektaObj = PrefabUtility.InstantiatePrefab(ektaPrefab, root.transform) as GameObject;
                ektaObj.name = "Laboratory_Ektacytometry_Bench";
                ektaObj.transform.localPosition = new Vector3(-62.0f, 0.02f, -50.0f);
            }

            // Laboratory Intracompartmental Slit-Catheter Pressure & PtiO2 Luminescence Cart (Master 3D)
            var manoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Intracompartmental_Pressure_Manometer_3D.fbx");
            if (manoPrefab != null)
            {
                var manoObj = PrefabUtility.InstantiatePrefab(manoPrefab, root.transform) as GameObject;
                manoObj.name = "Laboratory_Intracompartmental_Manometer_Cart";
                manoObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 90.0f);
            }

            // Laboratory Bone Marrow Aspirate Concentrate (BMAC) & Stem Cell Filtration Station (Master 3D)
            var bmacPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_BMAC_StemCell_Filtration_Station_3D.fbx");
            if (bmacPrefab != null)
            {
                var bmacObj = PrefabUtility.InstantiatePrefab(bmacPrefab, root.transform) as GameObject;
                bmacObj.name = "Laboratory_BMAC_StemCell_Station";
                bmacObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -96.0f);
            }

            // Laboratory 40Hz Low-Frequency Tactile Vibroacoustic Sound Bed Resonance Lounge (Master 3D)
            var vibroBedPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Vibroacoustic_SoundBed_Capsule_3D.fbx");
            if (vibroBedPrefab != null)
            {
                var vBedObj = PrefabUtility.InstantiatePrefab(vibroBedPrefab, root.transform) as GameObject;
                vBedObj.name = "Laboratory_Vibroacoustic_SoundBed_Lounge";
                vBedObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -72.0f);
                vBedObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Wireless 256-Sensor Smart Insole Inductive Charging Dock (Master 3D)
            var insolePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Wireless_SmartInsole_Pressure_Dock_3D.fbx");
            if (insolePrefab != null)
            {
                var insoleObj = PrefabUtility.InstantiatePrefab(insolePrefab, root.transform) as GameObject;
                insoleObj.name = "Laboratory_SmartInsole_Pressure_Dock";
                insoleObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 96.0f);
            }

            // Laboratory Ultrasound-Guided Cryo-Neurolysis & Focal Nerve Blockade Cart (Master 3D)
            var cryoNeuroPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_CryoNeurolysis_Ultrasound_Cart_3D.fbx");
            if (cryoNeuroPrefab != null)
            {
                var cnObj = PrefabUtility.InstantiatePrefab(cryoNeuroPrefab, root.transform) as GameObject;
                cnObj.name = "Laboratory_CryoNeurolysis_Ultrasound_Cart";
                cnObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -102.0f);
            }

            // Laboratory Hyperbaric Oxygen Therapy (HBOT 1.5 ATA) Pressurized Chamber Pod (Master 3D)
            var hbot_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Hyperbaric_Oxygen_HBOT_Pod_3D.fbx");
            if (hbot_2Prefab != null)
            {
                var hbotObj = PrefabUtility.InstantiatePrefab(hbot_2Prefab, root.transform) as GameObject;
                hbotObj.name = "Laboratory_HBOT_Hyperbaric_Pod";
                hbotObj.transform.localPosition = new Vector3(-64.0f, 0.02f, -78.0f);
                hbotObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Laboratory Wireless 64-Grid High-Density Surface EMG (HD-sEMG) Charging Dock (Master 3D)
            var hdemgPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_HighDensity_EMG_Grid_Dock_3D.fbx");
            if (hdemgPrefab != null)
            {
                var hdemgObj = PrefabUtility.InstantiatePrefab(hdemgPrefab, root.transform) as GameObject;
                hdemgObj.name = "Laboratory_HD_EMG_Grid_Dock";
                hdemgObj.transform.localPosition = new Vector3(-49.0f, 0.02f, 102.0f);
            }

            // Laboratory Percutaneous Intratissue Electrolysis (EPI / Galvanic Needle) Console (Master 3D)
            var epiPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Galvanic_Electrolysis_EPI_Console_3D.fbx");
            if (epiPrefab != null)
            {
                var epiObj = PrefabUtility.InstantiatePrefab(epiPrefab, root.transform) as GameObject;
                epiObj.name = "Laboratory_EPI_Galvanic_Console";
                epiObj.transform.localPosition = new Vector3(-49.0f, 0.02f, -108.0f);
            }

            // Laboratory 3-Axis Motorized Robotic Gimbal Vestibular & Otolith Training Chair Rig (Master 3D)
            var vestPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laboratory_Centrifugal_Vestibular_Chair_Rig_3D.fbx");
            if (vestPrefab != null)
            {
                var vestObj = PrefabUtility.InstantiatePrefab(vestPrefab, root.transform) as GameObject;
                vestObj.name = "Laboratory_Vestibular_Gimbal_Chair_Rig";
                vestObj.transform.localPosition = new Vector3(-58.0f, 0.02f, -52.0f);
                vestObj.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Diamond League Giant Trophy Vault Showcase (Master 3D)
            var vaultPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Trophy_Vault_Display_3D.fbx");
            if (vaultPrefab != null)
            {
                var vault = PrefabUtility.InstantiatePrefab(vaultPrefab, root.transform) as GameObject;
                vault.name = "DiamondLeague_Crystal_Trophy_Vault";
                vault.transform.localPosition = new Vector3(-52.0f, 0.02f, -15.0f);
            }

            // Trackside Pyrotechnic Flame Projection Pillars (Master 3D)
            var flamePillarPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Flame_Pyrotechnic_Pillars_3D.fbx");
            if (flamePillarPrefab != null)
            {
                for (int fp = 0; fp < 4; fp++)
                {
                    float zPos = -30.0f + (fp * 20.0f);
                    var fpObj = PrefabUtility.InstantiatePrefab(flamePillarPrefab, apparatusGroup.transform) as GameObject;
                    fpObj.name = $"Flame_Projection_Pillar_{fp + 1}";
                    fpObj.transform.localPosition = new Vector3(-35.0f, 0.02f, zPos);
                }
            }

            // 95% Pure Oxygen & Electrolyte Bar (Master 3D)
            var oxygenPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Cryo_Oxygen_Bar_Station_3D.fbx");
            if (oxygenPrefab != null)
            {
                var oxy = PrefabUtility.InstantiatePrefab(oxygenPrefab, root.transform) as GameObject;
                oxy.name = "Pure_Oxygen_Recovery_Bar";
                oxy.transform.localPosition = new Vector3(-55.0f, 0.02f, 25.0f);
                oxy.transform.rotation = Quaternion.Euler(0, 90f, 0);
            }

            // Electronic Starters Pistol Rig with LED Strobe (Master 3D)
            var pistolPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Starters_Pistol_Rig_3D.fbx");
            if (pistolPrefab != null)
            {
                var pistol = PrefabUtility.InstantiatePrefab(pistolPrefab, apparatusGroup.transform) as GameObject;
                pistol.name = "Electronic_Starters_Pistol_Rig";
                pistol.transform.localPosition = new Vector3(-34.5f, 1.4f, -42.0f);
            }

            // Trackside Brass Lap Bell Tower (Master 3D)
            var bellPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Trackside_Lap_Bell_Tower_3D.fbx");
            if (bellPrefab != null)
            {
                var bell = PrefabUtility.InstantiatePrefab(bellPrefab, apparatusGroup.transform) as GameObject;
                bell.name = "Olympic_Brass_Lap_Bell_Tower";
                bell.transform.localPosition = new Vector3(-28.0f, 0.02f, 38.0f);
            }

            // IAAF Technical Delegate Doping Control Desk (Master 3D)
            var dopingPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/DopingControl_Delegate_Station_3D.fbx");
            if (dopingPrefab != null)
            {
                var doping = PrefabUtility.InstantiatePrefab(dopingPrefab, root.transform) as GameObject;
                doping.name = "Technical_Delegate_Doping_Station";
                doping.transform.localPosition = new Vector3(-55.0f, 0.02f, 42.0f);
                doping.transform.rotation = Quaternion.Euler(0, 45f, 0);
            }

            // Olympic Victory Gold Wreath & Floral Bouquet Stand (Master 3D)
            var wreathPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Victory_Wreath_Bouquet_Stand_3D.fbx");
            if (wreathPrefab != null)
            {
                var wreath = PrefabUtility.InstantiatePrefab(wreathPrefab, apparatusGroup.transform) as GameObject;
                wreath.name = "Victory_Gold_Wreath_Bouquet_Pedestal";
                wreath.transform.localPosition = new Vector3(3.5f, 0.02f, 25.0f);
            }

            // Trackside 4.2m Crowd Decibel Gauge Tower (Master 3D)
            var dbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Trackside_Decibel_Meter_Tower_3D.fbx");
            if (dbPrefab != null)
            {
                var db = PrefabUtility.InstantiatePrefab(dbPrefab, root.transform) as GameObject;
                db.name = "Trackside_Crowd_Decibel_Gauge_Tower";
                db.transform.localPosition = new Vector3(-36.0f, 0.02f, 15.0f);
            }

            // Hyperbaric 2.0 ATA Oxygen Soft-Tissue Pod (Master 3D)
            var hyperPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Hyperbaric_Oxygen_Capsule_3D.fbx");
            if (hyperPrefab != null)
            {
                var hyper = PrefabUtility.InstantiatePrefab(hyperPrefab, root.transform) as GameObject;
                hyper.name = "Hyperbaric_Oxygen_Chamber_Lab";
                hyper.transform.localPosition = new Vector3(-48.0f, 0.02f, 48.0f);
            }

            // 6.5m World Record Historic Digital Monolith Pylon (Master 3D)
            var pylonPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/WorldRecord_Historic_Digital_Pylon_3D.fbx");
            if (pylonPrefab != null)
            {
                var pylon = PrefabUtility.InstantiatePrefab(pylonPrefab, root.transform) as GameObject;
                pylon.name = "WorldRecord_Digital_Pylon_100m";
                pylon.transform.localPosition = new Vector3(-34.5f, 0.02f, -10.0f);
            }

            // Trackside High-Speed Thermal Imaging Camera Rig (Master 3D)
            var thermalPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Thermal_Imaging_Sprint_Rig_3D.fbx");
            if (thermalPrefab != null)
            {
                var thermal = PrefabUtility.InstantiatePrefab(thermalPrefab, apparatusGroup.transform) as GameObject;
                thermal.name = "Thermal_Imaging_LWIR_Sprint_Rig";
                thermal.transform.localPosition = new Vector3(-34.5f, 0.02f, 25.0f);
            }

            // Pneumatic Starting Block Calibration Testing Rig (Master 3D)
            var calibPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/StartingBlock_Pneumatic_Calibrator_3D.fbx");
            if (calibPrefab != null)
            {
                var calib = PrefabUtility.InstantiatePrefab(calibPrefab, root.transform) as GameObject;
                calib.name = "StartingBlock_Pneumatic_Calibrator_Lab";
                calib.transform.localPosition = new Vector3(-55.0f, 0.02f, 8.0f);
            }

            // IOC Olympic Finalists Diploma Credenza (Master 3D)
            var dipPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Diploma_Certificate_Case_3D.fbx");
            if (dipPrefab != null)
            {
                var dip = PrefabUtility.InstantiatePrefab(dipPrefab, root.transform) as GameObject;
                dip.name = "IOC_Olympic_Diploma_Credenza";
                dip.transform.localPosition = new Vector3(-55.0f, 0.02f, -8.0f);
            }

            // High-Speed Aerodynamic Smoke Flow Probe Rig (Master 3D)
            var smokePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/WindTunnel_Smoke_Probe_Rig_3D.fbx");
            if (smokePrefab != null)
            {
                var smoke = PrefabUtility.InstantiatePrefab(smokePrefab, apparatusGroup.transform) as GameObject;
                smoke.name = "Aerodynamic_Smoke_Streakline_Probe";
                smoke.transform.localPosition = new Vector3(-33.0f, 0.02f, 0.0f);
            }

            // +4°C Hydrotherapy Ice Bath Plunge Pool (Master 3D)
            var icePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Cryo_IceBath_Hydrotherapy_Pool_3D.fbx");
            if (icePrefab != null)
            {
                var ice = PrefabUtility.InstantiatePrefab(icePrefab, root.transform) as GameObject;
                ice.name = "Hydrotherapy_IceBath_Plunge_Pool";
                ice.transform.localPosition = new Vector3(-48.0f, 0.02f, 28.0f);
            }

            // Prandtl-Pitot Dynamic Pressure Anemometer Rig (Master 3D)
            var pitotPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Pitot_Tube_AirVelocity_Rig_3D.fbx");
            if (pitotPrefab != null)
            {
                var pitot = PrefabUtility.InstantiatePrefab(pitotPrefab, apparatusGroup.transform) as GameObject;
                pitot.name = "Prandtl_Pitot_AirSpeed_Rig";
                pitot.transform.localPosition = new Vector3(-33.0f, 0.02f, 12.0f);
            }

            // Titanium Olympic Relay Torch Memorial Plinth (Master 3D)
            var torchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Relay_Torch_Memorial_Stand_3D.fbx");
            if (torchPrefab != null)
            {
                var torch = PrefabUtility.InstantiatePrefab(torchPrefab, root.transform) as GameObject;
                torch.name = "Olympic_Relay_Torch_Plinth";
                torch.transform.localPosition = new Vector3(-55.0f, 0.02f, 0.0f);
            }

            // Pneumatic Athletic Spike Air-Blast Cleaner Station (Master 3D)
            var cleanerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_Cleaning_Pneumatic_Station_3D.fbx");
            if (cleanerPrefab != null)
            {
                var cleaner = PrefabUtility.InstantiatePrefab(cleanerPrefab, apparatusGroup.transform) as GameObject;
                cleaner.name = "Pneumatic_Spike_Cleaner_Station";
                cleaner.transform.localPosition = new Vector3(-35.5f, 0.02f, -38.0f);
            }

            // Anodized Gold 4x100m Relay Baton Presentation Cradle (Master 3D)
            var batonPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Relay_Baton_Stand_3D.fbx");
            if (batonPrefab != null)
            {
                var baton = PrefabUtility.InstantiatePrefab(batonPrefab, apparatusGroup.transform) as GameObject;
                baton.name = "Relay_Gold_Baton_Presentation_Stand";
                baton.transform.localPosition = new Vector3(-34.5f, 0.02f, -18.0f);
            }

            // Laser Particle Doppler Velocimetry (PDV) Tower (Master 3D)
            var pdvPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laser_Doppler_Velocimetry_Tower_3D.fbx");
            if (pdvPrefab != null)
            {
                var pdv = PrefabUtility.InstantiatePrefab(pdvPrefab, root.transform) as GameObject;
                pdv.name = "Green_Laser_PDV_Velocimetry_Tower";
                pdv.transform.localPosition = new Vector3(-36.0f, 0.02f, 32.0f);
            }

            // Full-Spectrum Infrared Cryo-Sauna Cabin (Master 3D)
            var sauna_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Infrared_Cryo_Sauna_Cabin_3D.fbx");
            if (sauna_2Prefab != null)
            {
                var sauna = PrefabUtility.InstantiatePrefab(sauna_2Prefab, root.transform) as GameObject;
                sauna.name = "FullSpectrum_Infrared_Sauna_Cabin";
                sauna.transform.localPosition = new Vector3(-48.0f, 0.02f, 18.0f);
            }

            // Sterling Silver Olympic Challenge Cup & Laurel Crown Vault (Master 3D)
            var cupPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Laurel_Crown_Cup_Vault_3D.fbx");
            if (cupPrefab != null)
            {
                var cup = PrefabUtility.InstantiatePrefab(cupPrefab, root.transform) as GameObject;
                cup.name = "Olympic_Silver_Cup_Crown_Vault";
                cup.transform.localPosition = new Vector3(-55.0f, 0.02f, -18.0f);
            }

            // 650nm Red Laser Finish Line Projection Gantry (Master 3D)
            var gatePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laser_Slit_Projection_Gate_3D.fbx");
            if (gatePrefab != null)
            {
                var gate = PrefabUtility.InstantiatePrefab(gatePrefab, root.transform) as GameObject;
                gate.name = "Overhead_Laser_Finish_Projection_Gantry";
                gate.transform.localPosition = new Vector3(-34.5f, 0.02f, 42.0f);
            }

            // Pneumatic Gradient Compression Boots Lounge (Master 3D)
            var bootsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Pneumatic_Recovery_Boots_Station_3D.fbx");
            if (bootsPrefab != null)
            {
                var boots = PrefabUtility.InstantiatePrefab(bootsPrefab, root.transform) as GameObject;
                boots.name = "Compression_Boots_Recovery_Lounge";
                boots.transform.localPosition = new Vector3(-48.0f, 0.02f, 8.0f);
            }

            // In-Track Moving LED Pacer Rail (Wavelight) (Master 3D)
            var wavePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Wavelight_Pacer_Strip_Rail_3D.fbx");
            if (wavePrefab != null)
            {
                var wave = PrefabUtility.InstantiatePrefab(wavePrefab, apparatusGroup.transform) as GameObject;
                wave.name = "Wavelight_InTrack_Pacer_Rail";
                wave.transform.localPosition = new Vector3(-31.5f, 0.02f, 0.0f);
            }

            // Bronze Ancient Greek Racing Chariot Monument (Master 3D)
            var chariotPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Heritage_Chariot_Monument_3D.fbx");
            if (chariotPrefab != null)
            {
                var chariot = PrefabUtility.InstantiatePrefab(chariotPrefab, root.transform) as GameObject;
                chariot.name = "Olympic_Heritage_Bronze_Chariot_Monument";
                chariot.transform.localPosition = new Vector3(-55.0f, 0.02f, -28.0f);
            }

            // Localized -30°C Cold Air Cryo Therapy Jet Gun (Master 3D)
            var cryoJetPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Localized_Cryo_Air_Jet_3D.fbx");
            if (cryoJetPrefab != null)
            {
                var cryoJet = PrefabUtility.InstantiatePrefab(cryoJetPrefab, root.transform) as GameObject;
                cryoJet.name = "Localized_Cryo_Jet_Station";
                cryoJet.transform.localPosition = new Vector3(-48.0f, 0.02f, -2.0f);
            }

            // 8.5m Monumental Olympic Triumphal Victory Arch (Master 3D)
            var archPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Triumphal_Arch_Laurel_3D.fbx");
            if (archPrefab != null)
            {
                var arch = PrefabUtility.InstantiatePrefab(archPrefab, root.transform) as GameObject;
                arch.name = "Olympic_Triumphal_Victory_Arch";
                arch.transform.localPosition = new Vector3(0f, 0.02f, -115.0f);
            }

            // 65 km/h High-Speed Cable Matrix Dolly Rig (Master 3D)
            var dollyPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Cable_Matrix_Dolly_Rig_3D.fbx");
            if (dollyPrefab != null)
            {
                var dolly = PrefabUtility.InstantiatePrefab(dollyPrefab, root.transform) as GameObject;
                dolly.name = "Cable_Matrix_HighSpeed_Dolly_Rig";
                dolly.transform.localPosition = new Vector3(-38.0f, 8.5f, 0.0f);
            }

            // Resisted Sprint Towing Sled with Olympic Plates (Master 3D)
            var sledPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Pneumatic_Sprint_Towing_Sled_3D.fbx");
            if (sledPrefab != null)
            {
                var sled = PrefabUtility.InstantiatePrefab(sledPrefab, apparatusGroup.transform) as GameObject;
                sled.name = "Resisted_Sprint_Towing_Sled";
                sled.transform.localPosition = new Vector3(-34.5f, 0.02f, -28.0f);
            }

            // 14m Elevated Olympic VIP Commentary Skybox (Master 3D)
            var skyboxPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_VIP_Commentary_Skybox_3D.fbx");
            if (skyboxPrefab != null)
            {
                var skybox = PrefabUtility.InstantiatePrefab(skyboxPrefab, root.transform) as GameObject;
                skybox.name = "Olympic_VIP_Commentary_Skybox_Gantry";
                skybox.transform.localPosition = new Vector3(0f, 22.0f, -65.0f);
            }

            // British Pendulum Track Friction & Skid Tester Cart (Master 3D)
            var fricPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Friction_Pendulum_Cart_3D.fbx");
            if (fricPrefab != null)
            {
                var fric = PrefabUtility.InstantiatePrefab(fricPrefab, apparatusGroup.transform) as GameObject;
                fric.name = "Track_Surface_Friction_Tester_Cart";
                fric.transform.localPosition = new Vector3(-32.0f, 0.02f, -40.0f);
            }

            // High Jump Curved J-Approach Radar Marker (Master 3D)
            var hjRadarPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/HighJump_Approach_Radar_Marker_3D.fbx");
            if (hjRadarPrefab != null)
            {
                var hjRadar = PrefabUtility.InstantiatePrefab(hjRadarPrefab, apparatusGroup.transform) as GameObject;
                hjRadar.name = "HighJump_JCurve_Approach_Radar";
                hjRadar.transform.localPosition = new Vector3(15.0f, 0.02f, 8.0f);
            }

            // Accredited Trackside Press Photographer Pit (Master 3D)
            var pressPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Photographer_Media_Pit_Gantry_3D.fbx");
            if (pressPrefab != null)
            {
                var press = PrefabUtility.InstantiatePrefab(pressPrefab, root.transform) as GameObject;
                press.name = "Trackside_Press_Photographer_Pit";
                press.transform.localPosition = new Vector3(-38.0f, 0.02f, 44.0f);
            }

            // Trackside Barometric Meteorological Weather Mast (Master 3D)
            var weatherPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Trackside_Barometric_Weather_Station_3D.fbx");
            if (weatherPrefab != null)
            {
                var weather = PrefabUtility.InstantiatePrefab(weatherPrefab, root.transform) as GameObject;
                weather.name = "Trackside_Barometric_Weather_Mast";
                weather.transform.localPosition = new Vector3(36.0f, 0.02f, 0.0f);
            }

            // Kinesiology Taping & Musculoskeletal Ultrasound Station (Master 3D)
            var usPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Kinesiology_Taping_Ultrasound_Station_3D.fbx");
            if (usPrefab != null)
            {
                var usObj = PrefabUtility.InstantiatePrefab(usPrefab, root.transform) as GameObject;
                usObj.name = "Ultrasound_Kinesiology_Medical_Station";
                usObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -12.0f);
            }

            // Marathon & Long-Distance Hydration Refreshment Table (Master 3D)
            var hydraPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Marathon_Hydration_Refreshment_Station_3D.fbx");
            if (hydraPrefab != null)
            {
                var hydraObj = PrefabUtility.InstantiatePrefab(hydraPrefab, root.transform) as GameObject;
                hydraObj.name = "Marathon_Hydration_Refreshment_Table";
                hydraObj.transform.localPosition = new Vector3(38.0f, 0.02f, -25.0f);
            }

            // Track Surface Infrared Thermal Pyrometer Scanner (Master 3D)
            var thermPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Thermal_Laser_Scanner_3D.fbx");
            if (thermPrefab != null)
            {
                var thermObj = PrefabUtility.InstantiatePrefab(thermPrefab, apparatusGroup.transform) as GameObject;
                thermObj.name = "Track_Thermal_Infrared_Pyrometer";
                thermObj.transform.localPosition = new Vector3(-32.0f, 0.02f, 20.0f);
            }

            // 2.50m Discus & Hammer Concrete Throwing Circle (Master 3D)
            var discPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Discus_Circle_Throwing_Ring_3D.fbx");
            if (discPrefab != null)
            {
                var discObj = PrefabUtility.InstantiatePrefab(discPrefab, apparatusGroup.transform) as GameObject;
                discObj.name = "Discus_Hammer_Throwing_Circle_Master";
                discObj.transform.localPosition = new Vector3(22.0f, 0.02f, 20.0f);
            }

            // 9.5m Monumental Olympic Marathon Finish Gantry Arch (Master 3D)
            var marArchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Marathon_Finish_Arch_3D.fbx");
            if (marArchPrefab != null)
            {
                var marArchObj = PrefabUtility.InstantiatePrefab(marArchPrefab, root.transform) as GameObject;
                marArchObj.name = "Olympic_Marathon_Finish_Gantry_Arch";
                marArchObj.transform.localPosition = new Vector3(0f, 0.02f, 115.0f);
            }

            // Stalker ATS II Continuous Optical Laser Velocity Radar Gun (Master 3D)
            var radPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Optical_Laser_Velocity_Radar_3D.fbx");
            if (radPrefab != null)
            {
                var radObj = PrefabUtility.InstantiatePrefab(radPrefab, apparatusGroup.transform) as GameObject;
                radObj.name = "Stalker_Continuous_Velocity_Radar_Tripod";
                radObj.transform.localPosition = new Vector3(-32.0f, 0.02f, 50.0f);
            }

            // Laser Starting Block Angle Goniometer Calibration Rig (Master 3D)
            var gonioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/StartingBlock_Laser_Goniometer_3D.fbx");
            if (gonioPrefab != null)
            {
                var gonioObj = PrefabUtility.InstantiatePrefab(gonioPrefab, apparatusGroup.transform) as GameObject;
                gonioObj.name = "StartingBlock_Laser_Goniometer_Rig";
                gonioObj.transform.localPosition = new Vector3(-36.5f, 0.02f, -44.0f);
            }

            // Olympic International Broadcast Master Control Room Console (Master 3D)
            var mcrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Broadcast_MCR_Console_3D.fbx");
            if (mcrPrefab != null)
            {
                var mcrObj = PrefabUtility.InstantiatePrefab(mcrPrefab, root.transform) as GameObject;
                mcrObj.name = "Olympic_Broadcast_MCR_Console";
                mcrObj.transform.localPosition = new Vector3(-55.0f, 0.02f, -38.0f);
            }

            // Ultrasonic Micro-Droplet Wind Fog Particle Generator (Master 3D)
            var fogPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Wind_Particle_Fog_Generator_3D.fbx");
            if (fogPrefab != null)
            {
                var fogObj = PrefabUtility.InstantiatePrefab(fogPrefab, apparatusGroup.transform) as GameObject;
                fogObj.name = "Ultrasonic_Wind_Fog_Generator";
                fogObj.transform.localPosition = new Vector3(-33.0f, 0.02f, -22.0f);
            }

            // Javelin Optical Laser Release Angle Calibrator Rail (Master 3D)
            var javRailPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Javelin_Release_Laser_Calibrator_3D.fbx");
            if (javRailPrefab != null)
            {
                var javRail = PrefabUtility.InstantiatePrefab(javRailPrefab, apparatusGroup.transform) as GameObject;
                javRail.name = "Javelin_Laser_Release_Calibrator_Rail";
                javRail.transform.localPosition = new Vector3(25.0f, 0.02f, -8.0f);
            }

            // Official Olympic Post-Race Press Conference Dais Stage (Master 3D)
            var pressDaisPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PressConference_Auditorium_Stage_3D.fbx");
            if (pressDaisPrefab != null)
            {
                var pressDais = PrefabUtility.InstantiatePrefab(pressDaisPrefab, root.transform) as GameObject;
                pressDais.name = "Press_Conference_Auditorium_Dais";
                pressDais.transform.localPosition = new Vector3(-55.0f, 0.02f, 28.0f);
            }

            // Ground Surface Seismic Geophone Impact Sensor (Master 3D)
            var geoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Geophone_Seismic_Sensor_3D.fbx");
            if (geoPrefab != null)
            {
                var geoObj = PrefabUtility.InstantiatePrefab(geoPrefab, apparatusGroup.transform) as GameObject;
                geoObj.name = "Track_Seismic_Geophone_Footstrike_Sensor";
                geoObj.transform.localPosition = new Vector3(-33.5f, 0.01f, -36.0f);
            }

            // Thermal Balneotherapy Mineral Mud Pack Treatment Station (Master 3D)
            var mudPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Thermal_Recovery_MudPack_Station_3D.fbx");
            if (mudPrefab != null)
            {
                var mudObj = PrefabUtility.InstantiatePrefab(mudPrefab, root.transform) as GameObject;
                mudObj.name = "Thermal_Mineral_Mud_Recovery_Station";
                mudObj.transform.localPosition = new Vector3(-48.0f, 0.02f, 18.0f);
            }

            // Olympic International Broadcast Studio TV Anchor Desk (Master 3D)
            var studioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Broadcast_Studio_Anchor_Desk_3D.fbx");
            if (studioPrefab != null)
            {
                var studioObj = PrefabUtility.InstantiatePrefab(studioPrefab, root.transform) as GameObject;
                studioObj.name = "Olympic_Broadcast_Studio_Anchor_Desk";
                studioObj.transform.localPosition = new Vector3(0f, 22.0f, 65.0f);
            }

            // 3D Laser Holographic Ghost Avatar Pacer Turret (Master 3D)
            var holoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Laser_Holographic_Pacer_Projector_3D.fbx");
            if (holoPrefab != null)
            {
                var holoObj = PrefabUtility.InstantiatePrefab(holoPrefab, apparatusGroup.transform) as GameObject;
                holoObj.name = "Holographic_Ghost_Pacer_Turret";
                holoObj.transform.localPosition = new Vector3(-31.2f, 0.02f, -15.0f);
            }

            // 5.5m Competition Carbon Pole Vault Storage Rack (Master 3D)
            var pvRackPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PoleVault_Pole_Vaulting_Rack_3D.fbx");
            if (pvRackPrefab != null)
            {
                var pvObj = PrefabUtility.InstantiatePrefab(pvRackPrefab, apparatusGroup.transform) as GameObject;
                pvObj.name = "PoleVault_Carbon_Poles_Rack";
                pvObj.transform.localPosition = new Vector3(18.0f, 0.02f, -32.0f);
            }

            // Media Mixed Zone Boom-Mic Interview Gantry (Master 3D)
            var mzPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_BoomMic_Gantry_3D.fbx");
            if (mzPrefab != null)
            {
                var mzObj = PrefabUtility.InstantiatePrefab(mzPrefab, root.transform) as GameObject;
                mzObj.name = "MixedZone_BoomMic_Interview_Gantry";
                mzObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 48.0f);
            }

            // Track Elastomer Ground Shock Absorber Damping Bed (Master 3D)
            var shock_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Ground_Shock_Absorber_Bed_3D.fbx");
            if (shock_2Prefab != null)
            {
                var shockObj = PrefabUtility.InstantiatePrefab(shock_2Prefab, apparatusGroup.transform) as GameObject;
                shockObj.name = "Track_Elastomer_Shock_Absorber_Bed";
                shockObj.transform.localPosition = new Vector3(-33.0f, 0.01f, -4.0f);
            }

            // 3.2m High-Flow Cold Whirlpool Hydrotherapy Spa (Master 3D)
            var poolPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Cold_Whirlpool_Hydro_Spa_3D.fbx");
            if (poolPrefab != null)
            {
                var poolObj = PrefabUtility.InstantiatePrefab(poolPrefab, root.transform) as GameObject;
                poolObj.name = "Cold_Whirlpool_Hydro_Spa";
                poolObj.transform.localPosition = new Vector3(-48.0f, 0.02f, 28.0f);
            }

            // Elevated Official Omega Timekeeping Operations Pod (Master 3D)
            var timePodPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Omega_Timekeeping_Operations_Pod_3D.fbx");
            if (timePodPrefab != null)
            {
                var timePodObj = PrefabUtility.InstantiatePrefab(timePodPrefab, root.transform) as GameObject;
                timePodObj.name = "Omega_Official_Timekeeping_Pod";
                timePodObj.transform.localPosition = new Vector3(-38.0f, 6.5f, 42.0f);
            }

            // Optical Ground Stride Cadence & Step Length Light Curtain (Master 3D)
            var strideGatePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Optical_Ground_Stride_Gate_3D.fbx");
            if (strideGatePrefab != null)
            {
                var strideGateObj = PrefabUtility.InstantiatePrefab(strideGatePrefab, apparatusGroup.transform) as GameObject;
                strideGateObj.name = "Optical_Ground_Stride_Gate_Rig";
                strideGateObj.transform.localPosition = new Vector3(-34.5f, 0.02f, 10.0f);
            }

            // 2.135m Shot Put Concrete Ring with White Curved Toe-Board (Master 3D)
            var shotRingPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/ShotPut_StopBoard_Circle_Ring_3D.fbx");
            if (shotRingPrefab != null)
            {
                var shotRingObj = PrefabUtility.InstantiatePrefab(shotRingPrefab, apparatusGroup.transform) as GameObject;
                shotRingObj.name = "ShotPut_Throwing_Circle_Master";
                shotRingObj.transform.localPosition = new Vector3(22.0f, 0.02f, -18.0f);
            }

            // High-End Mixed Zone Television Flash Interview Studio Booth (Master 3D)
            var flashStudioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Flash_Interview_Studio_3D.fbx");
            if (flashStudioPrefab != null)
            {
                var flashStudioObj = PrefabUtility.InstantiatePrefab(flashStudioPrefab, root.transform) as GameObject;
                flashStudioObj.name = "MixedZone_Television_Flash_Studio";
                flashStudioObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 56.0f);
            }

            // Sprint Spike Puncture Force & Shear Traction Pressure Matrix (Master 3D)
            var spikePlatePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Spike_Puncture_Pressure_Plate_3D.fbx");
            if (spikePlatePrefab != null)
            {
                var spikePlateObj = PrefabUtility.InstantiatePrefab(spikePlatePrefab, apparatusGroup.transform) as GameObject;
                spikePlateObj.name = "Track_Spike_Traction_Matrix_Plate";
                spikePlateObj.transform.localPosition = new Vector3(-34.5f, 0.01f, -20.0f);
            }

            // 10.5m Infield Hammer Throw Safety Cage with Movable Pivot Gates (Master 3D)
            var hammerCagePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Hammer_Cage_Movable_Gate_3D.fbx");
            if (hammerCagePrefab != null)
            {
                var hammerCageObj = PrefabUtility.InstantiatePrefab(hammerCagePrefab, apparatusGroup.transform) as GameObject;
                hammerCageObj.name = "Hammer_Safety_Cage_With_Movable_Gates";
                hammerCageObj.transform.localPosition = new Vector3(22.0f, 0.02f, 20.0f);
            }

            // Gold Olympic Victory Lap National Flag Dispenser Pedestal (Master 3D)
            var flagStandPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_Victory_Flag_Dispenser_3D.fbx");
            if (flagStandPrefab != null)
            {
                var flagStandObj = PrefabUtility.InstantiatePrefab(flagStandPrefab, root.transform) as GameObject;
                flagStandObj.name = "Olympic_Victory_Flag_Dispenser_Stand";
                flagStandObj.transform.localPosition = new Vector3(-38.0f, 0.02f, 38.0f);
            }

            // Track Subsurface Quartz Shear Accelerometer Resonator Pylon (Master 3D)
            var accelPylonPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Subsurface_Accelerometer_Pylon_3D.fbx");
            if (accelPylonPrefab != null)
            {
                var accelPylonObj = PrefabUtility.InstantiatePrefab(accelPylonPrefab, apparatusGroup.transform) as GameObject;
                accelPylonObj.name = "Track_Subsurface_Accelerometer_Pylon";
                accelPylonObj.transform.localPosition = new Vector3(-33.5f, 0.02f, -12.0f);
            }

            // 9.0m x 3.0m Long Jump Sand Landing Pit & Optical Rake (Master 3D)
            var pitPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/LongJump_SandPit_Optical_Rake_3D.fbx");
            if (pitPrefab != null)
            {
                var pitObj = PrefabUtility.InstantiatePrefab(pitPrefab, apparatusGroup.transform) as GameObject;
                pitObj.name = "LongJump_SandPit_Landing_Master";
                pitObj.transform.localPosition = new Vector3(32.0f, 0.02f, 15.0f);
            }

            // Soundproof Mixed Zone Multi-Language Translation Cabin (Master 3D)
            var transPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Translation_Booth_3D.fbx");
            if (transPrefab != null)
            {
                var transObj = PrefabUtility.InstantiatePrefab(transPrefab, root.transform) as GameObject;
                transObj.name = "MixedZone_Simultaneous_Translation_Cabin";
                transObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 64.0f);
            }

            // Smart Insole Capacitive Pressure Sensor Calibration Bench (Master 3D)
            var insole_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/SmartInsole_Force_Calibrator_3D.fbx");
            if (insole_2Prefab != null)
            {
                var insoleObj = PrefabUtility.InstantiatePrefab(insole_2Prefab, root.transform) as GameObject;
                insoleObj.name = "Smart_Insole_Pressure_Calibrator_Bench";
                insoleObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -18.0f);
            }

            // Triple Jump 13m Takeoff Board with Plasticine Foul Strip (Master 3D)
            var tjPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/TripleJump_Phase_ForceBoard_3D.fbx");
            if (tjPrefab != null)
            {
                var tjObj = PrefabUtility.InstantiatePrefab(tjPrefab, apparatusGroup.transform) as GameObject;
                tjObj.name = "TripleJump_13m_Takeoff_Board";
                tjObj.transform.localPosition = new Vector3(32.0f, 0.02f, 2.0f);
            }

            // WADA Athlete Doping Escort Chaperone Control Post (Master 3D)
            var chapPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/DopingEscort_Chaperone_Desk_3D.fbx");
            if (chapPrefab != null)
            {
                var chapObj = PrefabUtility.InstantiatePrefab(chapPrefab, root.transform) as GameObject;
                chapObj.name = "WADA_Doping_Chaperone_Post";
                chapObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 72.0f);
            }

            // Plantar Fascia Windlass Mechanism Elastic Tension Rig (Master 3D)
            var fasciaPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Plantar_Fascia_Tension_Tester_3D.fbx");
            if (fasciaPrefab != null)
            {
                var fasciaObj = PrefabUtility.InstantiatePrefab(fasciaPrefab, root.transform) as GameObject;
                fasciaObj.name = "Plantar_Fascia_Elastic_Tension_Rig";
                fasciaObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -24.0f);
            }

            // Leica Geosystems Optical Laser Distance Total Station (Master 3D)
            var tsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/LongJump_Optical_Laser_TotalStation_3D.fbx");
            if (tsPrefab != null)
            {
                var tsObj = PrefabUtility.InstantiatePrefab(tsPrefab, apparatusGroup.transform) as GameObject;
                tsObj.name = "LongJump_Laser_TotalStation_Tripod";
                tsObj.transform.localPosition = new Vector3(36.0f, 0.02f, 25.0f);
            }

            // 5.5m Mixed Zone Articulated Jib Camera Crane Dolly (Master 3D)
            var jibPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Jib_Camera_Crane_3D.fbx");
            if (jibPrefab != null)
            {
                var jibObj = PrefabUtility.InstantiatePrefab(jibPrefab, root.transform) as GameObject;
                jibObj.name = "MixedZone_Articulated_Jib_Camera_Crane";
                jibObj.transform.localPosition = new Vector3(-42.0f, 0.02f, 78.0f);
            }

            // Clinical Shear Wave Ultrasound Elastography Diagnostic Cart (Master 3D)
            var elastoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Achilles_Elastography_Ultrasound_Cart_3D.fbx");
            if (elastoPrefab != null)
            {
                var elastoObj = PrefabUtility.InstantiatePrefab(elastoPrefab, root.transform) as GameObject;
                elastoObj.name = "Achilles_ShearWave_Elastography_Cart";
                elastoObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -30.0f);
            }

            // 6.8m High Jump / Pole Vault Crossbar Laser Hoist Elevator (Master 3D)
            var barElevPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/HighJump_Crossbar_Laser_Elevator_3D.fbx");
            if (barElevPrefab != null)
            {
                var barElevObj = PrefabUtility.InstantiatePrefab(barElevPrefab, apparatusGroup.transform) as GameObject;
                barElevObj.name = "Crossbar_Laser_Elevator_Hoist";
                barElevObj.transform.localPosition = new Vector3(18.0f, 0.02f, 12.0f);
            }

            // Press Photographer Telephoto Lens Dehumidified Dry Cabinet (Master 3D)
            var dryCabPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Media_Lens_DryCabinet_Station_3D.fbx");
            if (dryCabPrefab != null)
            {
                var dryCabObj = PrefabUtility.InstantiatePrefab(dryCabPrefab, root.transform) as GameObject;
                dryCabObj.name = "Press_Media_Lens_DryCabinet";
                dryCabObj.transform.localPosition = new Vector3(-38.0f, 0.02f, 52.0f);
            }

            // Track Plantar Shear & Propulsive Traction Force Bed (Master 3D)
            var shearPlatePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Track_Plantar_Shear_Traction_Plate_3D.fbx");
            if (shearPlatePrefab != null)
            {
                var shearPlateObj = PrefabUtility.InstantiatePrefab(shearPlatePrefab, apparatusGroup.transform) as GameObject;
                shearPlateObj.name = "Track_Plantar_Shear_Traction_Plate";
                shearPlateObj.transform.localPosition = new Vector3(-34.5f, 0.01f, -8.0f);
            }

            // 3.96m Heavy Oak Steeplechase Water-Jump Hurdle Barrier (Master 3D)
            var steeple_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Steeplechase_Hydraulic_Hurdle_3D.fbx");
            if (steeple_2Prefab != null)
            {
                var steepleObj = PrefabUtility.InstantiatePrefab(steeple_2Prefab, apparatusGroup.transform) as GameObject;
                steepleObj.name = "Steeplechase_Heavy_Oak_Hurdle_Barrier";
                steepleObj.transform.localPosition = new Vector3(28.0f, 0.02f, -32.0f);
            }

            // 4.2m Slit-Scan Photo-Finish Collinear Laser Alignment Mast (Master 3D)
            var slitMastPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/SlitScan_Laser_Alignment_Mast_3D.fbx");
            if (slitMastPrefab != null)
            {
                var slitMastObj = PrefabUtility.InstantiatePrefab(slitMastPrefab, root.transform) as GameObject;
                slitMastObj.name = "SlitScan_Laser_Alignment_Mast";
                slitMastObj.transform.localPosition = new Vector3(-34.5f, 0.02f, 43.5f);
            }

            // Sprint Spike Carbon Plate MTP Joint Longitudinal Bending Rig (Master 3D)
            var mtpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MtpJoint_Bending_Stiffness_Rig_3D.fbx");
            if (mtpPrefab != null)
            {
                var mtpObj = PrefabUtility.InstantiatePrefab(mtpPrefab, root.transform) as GameObject;
                mtpObj.name = "Spike_Carbon_MtpJoint_Bending_Rig";
                mtpObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -36.0f);
            }

            // 2.15m Discus / Hammer Throw Optical 360° Surveying Prism Pole (Master 3D)
            var prismPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Discus_Prism_Measuring_Pole_3D.fbx");
            if (prismPrefab != null)
            {
                var prismObj = PrefabUtility.InstantiatePrefab(prismPrefab, apparatusGroup.transform) as GameObject;
                prismObj.name = "Throwing_Surveying_Prism_Pole";
                prismObj.transform.localPosition = new Vector3(26.0f, 0.02f, 35.0f);
            }

            // Remote-Controlled In-Track Slit Trench Ground Camera Pod (Master 3D)
            var trenchCamPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Remote_SlitTrench_Camera_Pod_3D.fbx");
            if (trenchCamPrefab != null)
            {
                var trenchCamObj = PrefabUtility.InstantiatePrefab(trenchCamPrefab, apparatusGroup.transform) as GameObject;
                trenchCamObj.name = "SlitTrench_Remote_Ground_Camera_Pod";
                trenchCamObj.transform.localPosition = new Vector3(-34.5f, 0.01f, -48.0f);
            }

            // Sprint Spike Pin Ceramic Micro-Friction High-Temp Tribometer (Master 3D)
            var triboPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_Pin_Ceramic_Friction_Tester_3D.fbx");
            if (triboPrefab != null)
            {
                var triboObj = PrefabUtility.InstantiatePrefab(triboPrefab, root.transform) as GameObject;
                triboObj.name = "Spike_Pin_Ceramic_Tribometer_Bench";
                triboObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -42.0f);
            }

            // High Jump Optical Laser Takeoff Plant Pointer Bar (Master 3D)
            var hjPointPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/HighJump_Takeoff_Optical_Pointer_3D.fbx");
            if (hjPointPrefab != null)
            {
                var hjPointObj = PrefabUtility.InstantiatePrefab(hjPointPrefab, apparatusGroup.transform) as GameObject;
                hjPointObj.name = "HighJump_Optical_Plant_Pointer_Bar";
                hjPointObj.transform.localPosition = new Vector3(16.5f, 0.02f, 9.5f);
            }

            // Infield Diagonal Aerial Wire Trolley 4K Camera Pod (Master 3D)
            var trolleyPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Infield_Wire_Trolley_Camera_3D.fbx");
            if (trolleyPrefab != null)
            {
                var trolleyObj = PrefabUtility.InstantiatePrefab(trolleyPrefab, root.transform) as GameObject;
                trolleyObj.name = "Infield_Diagonal_Wire_Camera_Trolley";
                trolleyObj.transform.localPosition = new Vector3(12.0f, 14.5f, 0.0f);
            }

            // Sprint Spike Rearfoot PEBAX Cushioning Drop-Hammer Impactor (Master 3D)
            var impactPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_Heel_Impact_Cushioning_Tester_3D.fbx");
            if (impactPrefab != null)
            {
                var impactObj = PrefabUtility.InstantiatePrefab(impactPrefab, root.transform) as GameObject;
                impactObj.name = "Spike_Heel_Cushioning_DropHammer_Rig";
                impactObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -48.0f);
            }

            // 3.8m Discus / Hammer Sector Boundary Line Planar Laser Mast (Master 3D)
            var secMastPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Discus_Sector_Line_Laser_Mast_3D.fbx");
            if (secMastPrefab != null)
            {
                var secMastObj = PrefabUtility.InstantiatePrefab(secMastPrefab, apparatusGroup.transform) as GameObject;
                secMastObj.name = "Throwing_Sector_Line_Laser_Mast";
                secMastObj.transform.localPosition = new Vector3(20.0f, 0.02f, 2.0f);
            }

            // World Athletics TR5 Post-Race Spike Inspection Compliance Desk (Master 3D)
            var inspDeskPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_Inspection_Desk_3D.fbx");
            if (inspDeskPrefab != null)
            {
                var inspDeskObj = PrefabUtility.InstantiatePrefab(inspDeskPrefab, root.transform) as GameObject;
                inspDeskObj.name = "WA_TR5_Spike_Inspection_Desk";
                inspDeskObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 80.0f);
            }

            // Calf Triceps Surae Isometric Plantarflexion Dynamometer (Master 3D)
            var calfDynPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Calf_Triceps_Surae_Dynamometer_3D.fbx");
            if (calfDynPrefab != null)
            {
                var calfDynObj = PrefabUtility.InstantiatePrefab(calfDynPrefab, root.transform) as GameObject;
                calfDynObj.name = "Triceps_Surae_Isometric_Dynamometer";
                calfDynObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -54.0f);
            }

            // 7.2m Pole Vault Crossbar Reset Carbon Hoisting Pole (Master 3D)
            var forkPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PoleVault_Crossbar_Lifting_Fork_3D.fbx");
            if (forkPrefab != null)
            {
                var forkObj = PrefabUtility.InstantiatePrefab(forkPrefab, apparatusGroup.transform) as GameObject;
                forkObj.name = "PoleVault_Crossbar_Lifting_Fork";
                forkObj.transform.localPosition = new Vector3(-12.5f, 0.02f, -15.0f);
            }

            // Olympic Mixed Zone TV Broadcast Lens Signature Acrylic Board (Master 3D)
            var autoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Autograph_PlexiBoard_3D.fbx");
            if (autoPrefab != null)
            {
                var autoObj = PrefabUtility.InstantiatePrefab(autoPrefab, root.transform) as GameObject;
                autoObj.name = "MixedZone_Broadcast_Autograph_Screen";
                autoObj.transform.localPosition = new Vector3(-42.0f, 0.02f, 84.0f);
            }

            // 1st Metatarsal Hallux-Sesamoid Tactile Pressure Sensing Pad (Master 3D)
            var rayPadPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Metatarsal_FirstRay_Sensor_Pad_3D.fbx");
            if (rayPadPrefab != null)
            {
                var rayPadObj = PrefabUtility.InstantiatePrefab(rayPadPrefab, root.transform) as GameObject;
                rayPadObj.name = "FirstRay_Metatarsal_Pressure_Pad";
                rayPadObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -60.0f);
            }

            // High-Speed Hydraulic Pivot Ram for Hammer/Discus Throwing Cage (Master 3D)
            var actPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Hammer_Cage_Hydraulic_Actuator_3D.fbx");
            if (actPrefab != null)
            {
                var actObj = PrefabUtility.InstantiatePrefab(actPrefab, apparatusGroup.transform) as GameObject;
                actObj.name = "HammerCage_Hydraulic_Gate_Actuator";
                actObj.transform.localPosition = new Vector3(20.0f, 4.5f, 6.0f);
            }

            // 2.6m Olympic Broadcast Mixed Zone Micro-Perforated Acoustic Sound Baffle (Master 3D)
            var bafflePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Acoustic_Baffle_Wall_3D.fbx");
            if (bafflePrefab != null)
            {
                var baffleObj = PrefabUtility.InstantiatePrefab(bafflePrefab, root.transform) as GameObject;
                baffleObj.name = "MixedZone_Acoustic_Sound_Baffle_Wall";
                baffleObj.transform.localPosition = new Vector3(-42.0f, 0.02f, 90.0f);
            }

            // Sprint Spike Midfoot Chassis Torsional Rigidity Rheometer Bench (Master 3D)
            var torsionPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_Midfoot_Torsion_Dynamometer_3D.fbx");
            if (torsionPrefab != null)
            {
                var torsionObj = PrefabUtility.InstantiatePrefab(torsionPrefab, root.transform) as GameObject;
                torsionObj.name = "Spike_Midfoot_Torsional_Dynamometer";
                torsionObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -66.0f);
            }

            // 12m x 8m Pole Vault / High Jump Landing Mat Air Cushion Safety Ring (Master 3D)
            var airRingPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Vault_Landing_AirCushion_Ring_3D.fbx");
            if (airRingPrefab != null)
            {
                var airRingObj = PrefabUtility.InstantiatePrefab(airRingPrefab, apparatusGroup.transform) as GameObject;
                airRingObj.name = "Vault_Landing_AirCushion_Safety_Ring";
                airRingObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 0.0f);
            }

            // 55" High-Brightness Anti-Glare Broadcast Teleprompter Display (Master 3D)
            var prompterPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Teleprompter_Display_3D.fbx");
            if (prompterPrefab != null)
            {
                var prompterObj = PrefabUtility.InstantiatePrefab(prompterPrefab, root.transform) as GameObject;
                prompterObj.name = "MixedZone_Broadcast_Teleprompter_Screen";
                prompterObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 96.0f);
            }

            // Sprint Spike Rearfoot Thermoplastic Heel Cup Lateral Stability Tester (Master 3D)
            var heelCupPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Spike_HeelCup_Stability_Tester_3D.fbx");
            if (heelCupPrefab != null)
            {
                var heelCupObj = PrefabUtility.InstantiatePrefab(heelCupPrefab, root.transform) as GameObject;
                heelCupObj.name = "Spike_HeelCup_Stability_Tester_Bench";
                heelCupObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -72.0f);
            }

            // Pole Vault Steel Box Molded Rubber Warm-Up Protection Plug (Master 3D)
            var plugPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PoleVault_Box_Rubber_Protection_Plug_3D.fbx");
            if (plugPrefab != null)
            {
                var plugObj = PrefabUtility.InstantiatePrefab(plugPrefab, apparatusGroup.transform) as GameObject;
                plugObj.name = "PoleVault_Box_Protection_Rubber_Plug";
                plugObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -6.5f);
            }

            // Olympic Mixed Zone 8K Camera Lens Matte Box Sunshade Rig (Master 3D)
            var mattePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Broadcast_MatteBox_Rig_3D.fbx");
            if (mattePrefab != null)
            {
                var matteObj = PrefabUtility.InstantiatePrefab(mattePrefab, root.transform) as GameObject;
                matteObj.name = "MixedZone_Broadcast_Lens_MatteBox";
                matteObj.transform.localPosition = new Vector3(-42.0f, 0.02f, 98.0f);
            }

            // Plantar Fascia Longitudinal Arch 10Hz Cyclic Fatigue Rig (Master 3D)
            var fatPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Plantar_Fascia_Cyclic_Fatigue_Tester_3D.fbx");
            if (fatPrefab != null)
            {
                var fatObj = PrefabUtility.InstantiatePrefab(fatPrefab, root.transform) as GameObject;
                fatObj.name = "Plantar_Fascia_Cyclic_Fatigue_Rig";
                fatObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -78.0f);
            }

            // High Jump / Pole Vault Mobile Scissor-Lift Crossbar Leveling Laser Trolley (Master 3D)
            var levTrolleyPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Leveling_Laser_Trolley_3D.fbx");
            if (levTrolleyPrefab != null)
            {
                var levTrolleyObj = PrefabUtility.InstantiatePrefab(levTrolleyPrefab, apparatusGroup.transform) as GameObject;
                levTrolleyObj.name = "Crossbar_Leveling_Laser_Trolley";
                levTrolleyObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 8.0f);
            }

            // WADA Post-Race Athlete Doping Urine Specific Gravity Refractometer Station (Master 3D)
            var refrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Doping_Refractometer_Station_3D.fbx");
            if (refrPrefab != null)
            {
                var refrObj = PrefabUtility.InstantiatePrefab(refrPrefab, root.transform) as GameObject;
                refrObj.name = "WADA_Refractometer_Doping_Station";
                refrObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 86.0f);
            }

            // Calcaneal Heel Fat Pad Viscoelastic Servo-Hydraulic Indenter (Master 3D)
            var fatPadPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Calcaneal_FatPad_Dynamic_Indenter_3D.fbx");
            if (fatPadPrefab != null)
            {
                var fatPadObj = PrefabUtility.InstantiatePrefab(fatPadPrefab, root.transform) as GameObject;
                fatPadObj.name = "Calcaneal_FatPad_Servo_Indenter_Rig";
                fatPadObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -84.0f);
            }

            // 5.5m Competition Vaulting Pole Dynamic 3-Point Flex Calibration Jig (Master 3D)
            var poleJigPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/PoleVault_Pole_Dynamic_Bending_Jig_3D.fbx");
            if (poleJigPrefab != null)
            {
                var poleJigObj = PrefabUtility.InstantiatePrefab(poleJigPrefab, apparatusGroup.transform) as GameObject;
                poleJigObj.name = "PoleVault_Pole_Bending_Calibration_Jig";
                poleJigObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 15.0f);
            }

            // 3.5m x 2.5m Mixed Zone Interactive Glass LED Telemetry Floor Stage (Master 3D)
            var stage_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_LED_Floor_Telemetry_Stage_3D.fbx");
            if (stage_2Prefab != null)
            {
                var stageObj = PrefabUtility.InstantiatePrefab(stage_2Prefab, root.transform) as GameObject;
                stageObj.name = "MixedZone_LED_Floor_Telemetry_Dais";
                stageObj.transform.localPosition = new Vector3(-42.0f, 0.02f, 104.0f);
            }

            // Flexor Hallucis Longus (FHL) Big Toe Pre-Flight Traction Dynamometer (Master 3D)
            var fhlPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Flexor_Hallucis_Longus_Dynamometer_3D.fbx");
            if (fhlPrefab != null)
            {
                var fhlObj = PrefabUtility.InstantiatePrefab(fhlPrefab, root.transform) as GameObject;
                fhlObj.name = "FHL_BigToe_Plantarflexion_Dynamometer";
                fhlObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -90.0f);
            }

            // Concrete Throwing Circle Surface Dynamic Friction Certification Cart (Master 3D)
            var frictCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Throwing_Circle_Friction_Cart_3D.fbx");
            if (frictCartPrefab != null)
            {
                var frictCartObj = PrefabUtility.InstantiatePrefab(frictCartPrefab, apparatusGroup.transform) as GameObject;
                frictCartObj.name = "Throwing_Circle_Friction_Tester_Cart";
                frictCartObj.transform.localPosition = new Vector3(20.0f, 0.02f, -6.0f);
            }

            // 19" 128-Port SMPTE Optical Fiber Mixed-Zone Broadcast Patch Rack (Master 3D)
            var fiberRackPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Fiber_Patch_Rack_3D.fbx");
            if (fiberRackPrefab != null)
            {
                var fiberRackObj = PrefabUtility.InstantiatePrefab(fiberRackPrefab, root.transform) as GameObject;
                fiberRackObj.name = "MixedZone_Fiber_Patch_Rack";
                fiberRackObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 108.0f);
            }

            // Peroneus Longus Lateral Footarch Cuboid Pulley Lock Dynamometer (Master 3D)
            var peronPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Peroneus_Longus_Dynamometer_3D.fbx");
            if (peronPrefab != null)
            {
                var peronObj = PrefabUtility.InstantiatePrefab(peronPrefab, root.transform) as GameObject;
                peronObj.name = "Peroneus_Longus_Cuboid_Dynamometer";
                peronObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -96.0f);
            }

            // 4.8m High Jump / Pole Vault Telescopic Crossbar Storage & Transport Carrier Tube (Master 3D)
            var tubePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Telescopic_Carrier_Tube_3D.fbx");
            if (tubePrefab != null)
            {
                var tubeObj = PrefabUtility.InstantiatePrefab(tubePrefab, apparatusGroup.transform) as GameObject;
                tubeObj.name = "Crossbar_Storage_Carrier_Tube";
                tubeObj.transform.localPosition = new Vector3(18.0f, 0.02f, 18.0f);
            }

            // WADA Olympic Athlete Blood Sample Temperature-Logged Cryo Transport Case (Master 3D)
            var cryoCasePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Doping_Blood_Transport_CryoBox_3D.fbx");
            if (cryoCasePrefab != null)
            {
                var cryoCaseObj = PrefabUtility.InstantiatePrefab(cryoCasePrefab, root.transform) as GameObject;
                cryoCaseObj.name = "WADA_Blood_Cryo_Transport_Box";
                cryoCaseObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 92.0f);
            }

            // Tibialis Anterior Ankle Dorsiflexion Pre-Strike Pretensioning Dynamometer (Master 3D)
            var tibPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Tibialis_Anterior_Dynamometer_3D.fbx");
            if (tibPrefab != null)
            {
                var tibObj = PrefabUtility.InstantiatePrefab(tibPrefab, root.transform) as GameObject;
                tibObj.name = "Tibialis_Anterior_Dorsiflexion_Dynamometer";
                tibObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -102.0f);
            }

            // 3.2m x 2.0m Infield Turf Protective Polycarbonate Shield Ramp (Master 3D)
            var turfShieldPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Throwing_Turf_Shield_Ramp_3D.fbx");
            if (turfShieldPrefab != null)
            {
                var turfShieldObj = PrefabUtility.InstantiatePrefab(turfShieldPrefab, apparatusGroup.transform) as GameObject;
                turfShieldObj.name = "Throwing_Infield_Turf_Shield_Ramp";
                turfShieldObj.transform.localPosition = new Vector3(22.0f, 0.02f, 15.0f);
            }

            // 2.8m Olympic Mixed Zone Bi-Color CRI 98+ Studio Softbox Light Stand (Master 3D)
            var softboxPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Studio_Softbox_Light_3D.fbx");
            if (softboxPrefab != null)
            {
                var softboxObj = PrefabUtility.InstantiatePrefab(softboxPrefab, root.transform) as GameObject;
                softboxObj.name = "MixedZone_Studio_LED_Softbox_Light";
                softboxObj.transform.localPosition = new Vector3(-40.0f, 0.02f, 114.0f);
            }

            // Quadratus Plantae Oblique Vector Realignment & Clawing Prevention Dynamometer (Master 3D)
            var quadPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Quadratus_Plantae_Dynamometer_3D.fbx");
            if (quadPrefab != null)
            {
                var quadObj = PrefabUtility.InstantiatePrefab(quadPrefab, root.transform) as GameObject;
                quadObj.name = "Quadratus_Plantae_Vector_Dynamometer";
                quadObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -108.0f);
            }

            // 4.5m Hammer / Discus Protective Safety Net Ratchet Tensioning Winch Tower (Master 3D)
            var winchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Hammer_Cage_Net_Tension_Winch_3D.fbx");
            if (winchPrefab != null)
            {
                var winchObj = PrefabUtility.InstantiatePrefab(winchPrefab, apparatusGroup.transform) as GameObject;
                winchObj.name = "HammerCage_Net_Tension_Winch_Mast";
                winchObj.transform.localPosition = new Vector3(24.0f, 0.02f, 8.0f);
            }

            // Motorized RF & Satellite Aerial Drone Tracking Uplink Dish Terminal (Master 3D)
            var dishPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Drone_Uplink_Dish_3D.fbx");
            if (dishPrefab != null)
            {
                var dishObj = PrefabUtility.InstantiatePrefab(dishPrefab, root.transform) as GameObject;
                dishObj.name = "MixedZone_Drone_Uplink_Tracking_Dish";
                dishObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 118.0f);
            }

            // Plantar Lumbricals Interphalangeal Extension & Spike Grip Dynamometer (Master 3D)
            var lumbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Plantar_Lumbricals_Dynamometer_3D.fbx");
            if (lumbPrefab != null)
            {
                var lumbObj = PrefabUtility.InstantiatePrefab(lumbPrefab, root.transform) as GameObject;
                lumbObj.name = "Plantar_Lumbricals_Extension_Dynamometer";
                lumbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -114.0f);
            }

            // 5.2m High Jump / Pole Vault EVA Foam Crossbar Landing Catch Trough Bumper (Master 3D)
            var bumperPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Landing_Catch_Bumper_3D.fbx");
            if (bumperPrefab != null)
            {
                var bumperObj = PrefabUtility.InstantiatePrefab(bumperPrefab, apparatusGroup.transform) as GameObject;
                bumperObj.name = "Crossbar_Landing_Catch_Bumper_Trough";
                bumperObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -8.5f);
            }

            // 16-Channel Olympic Mixed Zone Simultaneous Audio Translation Console Desk (Master 3D)
            var consolePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Soundproof_Audio_Console_3D.fbx");
            if (consolePrefab != null)
            {
                var consoleObj = PrefabUtility.InstantiatePrefab(consolePrefab, root.transform) as GameObject;
                consoleObj.name = "MixedZone_Audio_Translation_Console";
                consoleObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 122.0f);
            }

            // Dorsal Interossei Transverse Metatarsal Arch Rigidity Dynamometer (Master 3D)
            var dioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Dorsal_Interossei_Dynamometer_3D.fbx");
            if (dioPrefab != null)
            {
                var dioObj = PrefabUtility.InstantiatePrefab(dioPrefab, root.transform) as GameObject;
                dioObj.name = "Dorsal_Interossei_Transverse_Arch_Dynamometer";
                dioObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -120.0f);
            }

            // 40kg Cast-Iron Upright Base Wind Ballast Weight Ring (Master 3D)
            var ballastPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Upright_Base_Ballast_Weight_3D.fbx");
            if (ballastPrefab != null)
            {
                var ballastObj = PrefabUtility.InstantiatePrefab(ballastPrefab, apparatusGroup.transform) as GameObject;
                ballastObj.name = "Upright_Base_CastIron_Ballast_Ring";
                ballastObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -4.2f);
            }

            // 500m Tactical Fiber-Optic Cable Reel Mobile Drum Cart (Master 3D)
            var fiberCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Active_Fiber_Drum_Cart_3D.fbx");
            if (fiberCartPrefab != null)
            {
                var fiberCartObj = PrefabUtility.InstantiatePrefab(fiberCartPrefab, root.transform) as GameObject;
                fiberCartObj.name = "MixedZone_Active_Fiber_Drum_Cart";
                fiberCartObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 126.0f);
            }

            // Plantar Interossei Multi-Digit Adduction & Rigid Lever Lock Dynamometer (Master 3D)
            var pioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Plantar_Interossei_Dynamometer_3D.fbx");
            if (pioPrefab != null)
            {
                var pioObj = PrefabUtility.InstantiatePrefab(pioPrefab, root.transform) as GameObject;
                pioObj.name = "Plantar_Interossei_Lever_Dynamometer";
                pioObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -126.0f);
            }

            // High Jump / Pole Vault Optical Laser Distance Target Sight Clamp (Master 3D)
            var sightPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Laser_Target_Sight_3D.fbx");
            if (sightPrefab != null)
            {
                var sightObj = PrefabUtility.InstantiatePrefab(sightPrefab, apparatusGroup.transform) as GameObject;
                sightObj.name = "Crossbar_Center_Laser_Target_Sight";
                sightObj.transform.localPosition = new Vector3(-12.0f, 2.45f, 0.0f);
            }

            // Heavy-Duty 5-Channel Broadcast Umbilical Cable Bridge Protection Ramp (Master 3D)
            var rampPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Cable_Bridge_Ramp_3D.fbx");
            if (rampPrefab != null)
            {
                var rampObj = PrefabUtility.InstantiatePrefab(rampPrefab, root.transform) as GameObject;
                rampObj.name = "MixedZone_Cable_Bridge_Ramp";
                rampObj.transform.localPosition = new Vector3(-38.0f, 0.02f, 130.0f);
            }

            // Flexor Digitorum Brevis (FDB) Dynamic Arch Truss Reinforcement Dynamometer (Master 3D)
            var fdbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Flexor_Digitorum_Brevis_Dynamometer_3D.fbx");
            if (fdbPrefab != null)
            {
                var fdbObj = PrefabUtility.InstantiatePrefab(fdbPrefab, root.transform) as GameObject;
                fdbObj.name = "FDB_Arch_Truss_Dynamometer";
                fdbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -132.0f);
            }

            // Infield Upright In-Ground Anchor Socket Stainless Steel Waterproof Cover Cap (Master 3D)
            var capPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Upright_Ground_Socket_Cap_3D.fbx");
            if (capPrefab != null)
            {
                var capObj = PrefabUtility.InstantiatePrefab(capPrefab, apparatusGroup.transform) as GameObject;
                capObj.name = "Upright_InGround_Socket_Cover_Cap";
                capObj.transform.localPosition = new Vector3(-12.0f, 0.005f, -2.5f);
            }

            // Stainless Steel Cable Strain-Relief Post with Cam-Lock Clamps (Master 3D)
            var postPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Cable_StrainRelief_Post_3D.fbx");
            if (postPrefab != null)
            {
                var postObj = PrefabUtility.InstantiatePrefab(postPrefab, root.transform) as GameObject;
                postObj.name = "MixedZone_Cable_StrainRelief_Post";
                postObj.transform.localPosition = new Vector3(-36.0f, 0.02f, 134.0f);
            }

            // Abductor Hallucis Medial Longitudinal Arch Pillar Dynamometer (Master 3D)
            var abhPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Abductor_Hallucis_Dynamometer_3D.fbx");
            if (abhPrefab != null)
            {
                var abhObj = PrefabUtility.InstantiatePrefab(abhPrefab, root.transform) as GameObject;
                abhObj.name = "Abductor_Hallucis_Pillar_Dynamometer";
                abhObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -138.0f);
            }

            // 6.5m Telescopic Crossbar Elevation Height Measuring Gauge Stick (Master 3D)
            var stickPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Height_Optical_Gauge_3D.fbx");
            if (stickPrefab != null)
            {
                var stickObj = PrefabUtility.InstantiatePrefab(stickPrefab, apparatusGroup.transform) as GameObject;
                stickObj.name = "Crossbar_Height_Measuring_Stick";
                stickObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 2.8f);
            }

            // 3.5m Telescoping Mixed Zone Wireless Microphone UHF Antenna Mast (Master 3D)
            var antPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Wireless_Mic_Antenna_Mast_3D.fbx");
            if (antPrefab != null)
            {
                var antObj = PrefabUtility.InstantiatePrefab(antPrefab, root.transform) as GameObject;
                antObj.name = "MixedZone_Wireless_Mic_Antenna_Mast";
                antObj.transform.localPosition = new Vector3(-34.0f, 0.02f, 138.0f);
            }

            // Abductor Digiti Minimi Lateral Arch Column Rigidity Dynamometer (Master 3D)
            var admPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Abductor_DigitiMinimi_Dynamometer_3D.fbx");
            if (admPrefab != null)
            {
                var admObj = PrefabUtility.InstantiatePrefab(admPrefab, root.transform) as GameObject;
                admObj.name = "Abductor_DigitiMinimi_Dynamometer";
                admObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -144.0f);
            }

            // 34.92° Throwing Sector Boundary Line Green Laser Autonomous Alignment Rover (Master 3D)
            var rover_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Sector_Boundary_Laser_Rover_3D.fbx");
            if (rover_2Prefab != null)
            {
                var roverObj = PrefabUtility.InstantiatePrefab(rover_2Prefab, apparatusGroup.transform) as GameObject;
                roverObj.name = "Sector_Boundary_Laser_Rover";
                roverObj.transform.localPosition = new Vector3(26.0f, 0.02f, 22.0f);
            }

            // 8-Bay Broadcast Intercom Transceiver Desktop Charger Base (Master 3D)
            var packPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Intercom_Charger_Base_3D.fbx");
            if (packPrefab != null)
            {
                var packObj = PrefabUtility.InstantiatePrefab(packPrefab, root.transform) as GameObject;
                packObj.name = "MixedZone_Intercom_Charger_Station";
                packObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 130.0f);
            }

            // Flexor Digiti Minimi Brevis (FDMB) 5th Toe Ground Lock Dynamometer (Master 3D)
            var fdmbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Flexor_DigitiMinimi_Dynamometer_3D.fbx");
            if (fdmbPrefab != null)
            {
                var fdmbObj = PrefabUtility.InstantiatePrefab(fdmbPrefab, root.transform) as GameObject;
                fdmbObj.name = "FDMB_5thToe_Lock_Dynamometer";
                fdmbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -150.0f);
            }

            // 4.2m Quick-Draw Replacement Crossbar Storage Holster Response Cart (Master 3D)
            var holsterPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Replacement_Holster_Cart_3D.fbx");
            if (holsterPrefab != null)
            {
                var holsterObj = PrefabUtility.InstantiatePrefab(holsterPrefab, apparatusGroup.transform) as GameObject;
                holsterObj.name = "Crossbar_Replacement_Holster_Cart";
                holsterObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -12.5f);
            }

            // Carbon Fiber Anti-Glare Teleprompter Sunshade Bezel Hood (Master 3D)
            var hoodPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Prompter_Hood_Bezel_3D.fbx");
            if (hoodPrefab != null)
            {
                var hoodObj = PrefabUtility.InstantiatePrefab(hoodPrefab, root.transform) as GameObject;
                hoodObj.name = "MixedZone_Prompter_Sunshade_Hood";
                hoodObj.transform.localPosition = new Vector3(-45.0f, 1.45f, 96.0f);
            }

            // Adductor Hallucis Dual-Head Dynamic Metatarsal Binding Dynamometer (Master 3D)
            var addhPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Adductor_Hallucis_Dynamometer_3D.fbx");
            if (addhPrefab != null)
            {
                var addhObj = PrefabUtility.InstantiatePrefab(addhPrefab, root.transform) as GameObject;
                addhObj.name = "Adductor_Hallucis_Tie_Dynamometer";
                addhObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -156.0f);
            }

            // High Jump / Pole Vault Optical Crossbar Deflection & Camber Angle Laser Goniometer (Master 3D)
            var gonio_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Elevation_Goniometer_3D.fbx");
            if (gonio_2Prefab != null)
            {
                var gonioObj = PrefabUtility.InstantiatePrefab(gonio_2Prefab, apparatusGroup.transform) as GameObject;
                gonioObj.name = "Crossbar_Elevation_Laser_Goniometer";
                gonioObj.transform.localPosition = new Vector3(-12.0f, 2.45f, 1.8f);
            }

            // 400x Digital Optical SMPTE Fiber Ferrule Inspection & Cleaning Microscope Station (Master 3D)
            var microPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Fiber_Inspection_Microscope_3D.fbx");
            if (microPrefab != null)
            {
                var microObj = PrefabUtility.InstantiatePrefab(microPrefab, root.transform) as GameObject;
                microObj.name = "MixedZone_Fiber_Inspection_Station";
                microObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 134.0f);
            }

            // Flexor Hallucis Brevis (FHB) Dual-Belly Sesamoid Fulcrum Dynamometer (Master 3D)
            var fhbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Flexor_HallucisBrevis_Dynamometer_3D.fbx");
            if (fhbPrefab != null)
            {
                var fhbObj = PrefabUtility.InstantiatePrefab(fhbPrefab, root.transform) as GameObject;
                fhbObj.name = "FHB_Sesamoid_Gliding_Dynamometer";
                fhbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -162.0f);
            }

            // High Jump / Pole Vault Crossbar End Peg Friction-Textured Silicone Sleeve (Master 3D)
            var sleevePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_EndPeg_Silicone_Sleeve_3D.fbx");
            if (sleevePrefab != null)
            {
                var sleeveObj = PrefabUtility.InstantiatePrefab(sleevePrefab, apparatusGroup.transform) as GameObject;
                sleeveObj.name = "Crossbar_EndPeg_Silicone_Sleeve";
                sleeveObj.transform.localPosition = new Vector3(-12.0f, 2.45f, -1.95f);
            }

            // Automated Optical Fiber Core-Alignment Fusion Splicer Mobile Flight-Case Bench (Master 3D)
            var splicerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Fiber_Splicer_Workbench_3D.fbx");
            if (splicerPrefab != null)
            {
                var splicerObj = PrefabUtility.InstantiatePrefab(splicerPrefab, root.transform) as GameObject;
                splicerObj.name = "MixedZone_Fiber_Splicer_Workbench";
                splicerObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 138.0f);
            }

            // Opponens Digiti Minimi Lateral Arch Cupping & Opposition Dynamometer (Master 3D)
            var odmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Opponens_DigitiMinimi_Dynamometer_3D.fbx");
            if (odmPrefab != null)
            {
                var odmObj = PrefabUtility.InstantiatePrefab(odmPrefab, root.transform) as GameObject;
                odmObj.name = "ODM_Lateral_Cupping_Dynamometer";
                odmObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -168.0f);
            }

            // High Jump / Pole Vault Crossbar Ground Transport Rubberized Dual-Wheel Dolly (Master 3D)
            var dolly_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Ground_Wheel_Dolly_3D.fbx");
            if (dolly_2Prefab != null)
            {
                var dollyObj = PrefabUtility.InstantiatePrefab(dolly_2Prefab, apparatusGroup.transform) as GameObject;
                dollyObj.name = "Crossbar_Ground_Wheel_Dolly";
                dollyObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -15.5f);
            }

            // Ruggedized Handheld Optical Time-Domain Reflectometer (OTDR) Fiber Analyzer (Master 3D)
            var otdrPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_OTDR_Fiber_Analyzer_3D.fbx");
            if (otdrPrefab != null)
            {
                var otdrObj = PrefabUtility.InstantiatePrefab(otdrPrefab, root.transform) as GameObject;
                otdrObj.name = "MixedZone_OTDR_Fiber_Analyzer";
                otdrObj.transform.localPosition = new Vector3(-45.0f, 1.05f, 138.0f);
            }

            // Extensor Digitorum Brevis (EDB) Pre-Touchdown Elevation Dynamometer (Master 3D)
            var edbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Extensor_DigitorumBrevis_Dynamometer_3D.fbx");
            if (edbPrefab != null)
            {
                var edbObj = PrefabUtility.InstantiatePrefab(edbPrefab, root.transform) as GameObject;
                edbObj.name = "EDB_Dorsal_Elevation_Dynamometer";
                edbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -174.0f);
            }

            // High Jump / Pole Vault Crossbar Dual Cylindrical Scrubbing Brush Cleaning Cradle (Master 3D)
            var cradlePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Ground_Cleaning_Cradle_3D.fbx");
            if (cradlePrefab != null)
            {
                var cradleObj = PrefabUtility.InstantiatePrefab(cradlePrefab, apparatusGroup.transform) as GameObject;
                cradleObj.name = "Crossbar_Cleaning_Cradle";
                cradleObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -18.5f);
            }

            // High-Visibility 650nm Red Visual Fault Locator (VFL) Laser Pen Magnetic Dock (Master 3D)
            var vflPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_VFL_Laser_Pen_Holster_3D.fbx");
            if (vflPrefab != null)
            {
                var vflObj = PrefabUtility.InstantiatePrefab(vflPrefab, root.transform) as GameObject;
                vflObj.name = "MixedZone_VFL_Laser_Dock";
                vflObj.transform.localPosition = new Vector3(-45.0f, 1.05f, 142.0f);
            }

            // Extensor Hallucis Brevis (EHB) Great Toe Elevation & Clearance Dynamometer (Master 3D)
            var ehbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Extensor_HallucisBrevis_Dynamometer_3D.fbx");
            if (ehbPrefab != null)
            {
                var ehbObj = PrefabUtility.InstantiatePrefab(ehbPrefab, root.transform) as GameObject;
                ehbObj.name = "EHB_Hallux_Clearance_Dynamometer";
                ehbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -180.0f);
            }

            // 8-Bay Infield Crossbar Anodized Aluminum Wall Storage Rack (Master 3D)
            var rack_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Storage_Wall_Rack_3D.fbx");
            if (rack_2Prefab != null)
            {
                var rackObj = PrefabUtility.InstantiatePrefab(rack_2Prefab, apparatusGroup.transform) as GameObject;
                rackObj.name = "Crossbar_Storage_Wall_Rack";
                rackObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -22.5f);
            }

            // Calibrated Dual-Wavelength (1310/1550nm) Broadcast Optical Power Meter (Master 3D)
            var opmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Optical_Power_Meter_3D.fbx");
            if (opmPrefab != null)
            {
                var opmObj = PrefabUtility.InstantiatePrefab(opmPrefab, root.transform) as GameObject;
                opmObj.name = "MixedZone_Optical_Power_Meter";
                opmObj.transform.localPosition = new Vector3(-45.0f, 1.05f, 146.0f);
            }

            // Gastrocnemius Medial Head High-Velocity Recoil Dynamometer (Master 3D)
            var gastroPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Gastrocnemius_MedialHead_Dynamometer_3D.fbx");
            if (gastroPrefab != null)
            {
                var gastroObj = PrefabUtility.InstantiatePrefab(gastroPrefab, root.transform) as GameObject;
                gastroObj.name = "Gastrocnemius_Medial_Recoil_Dynamometer";
                gastroObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -186.0f);
            }

            // 4.0m Precision Titanium Optical Crossbar Camber Verification Straightedge Jig (Master 3D)
            var edgePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Camber_Straightedge_Jig_3D.fbx");
            if (edgePrefab != null)
            {
                var edgeObj = PrefabUtility.InstantiatePrefab(edgePrefab, apparatusGroup.transform) as GameObject;
                edgeObj.name = "Crossbar_Camber_Straightedge_Jig";
                edgeObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -25.5f);
            }

            // 24-Fiber High-Density MPO/MTP Ultra-Low-Loss Breakout Patch Cassette Module (Master 3D)
            var mpoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_MPO_Cassette_Module_3D.fbx");
            if (mpoPrefab != null)
            {
                var mpoObj = PrefabUtility.InstantiatePrefab(mpoPrefab, root.transform) as GameObject;
                mpoObj.name = "MixedZone_MPO_Cassette_Module";
                mpoObj.transform.localPosition = new Vector3(-45.0f, 1.05f, 150.0f);
            }

            // Gastrocnemius Lateral Head Centripetal Torque & Stabilization Dynamometer (Master 3D)
            var latPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Gastrocnemius_LateralHead_Dynamometer_3D.fbx");
            if (latPrefab != null)
            {
                var latObj = PrefabUtility.InstantiatePrefab(latPrefab, root.transform) as GameObject;
                latObj.name = "Gastrocnemius_Lateral_Stabilizer_Dynamometer";
                latObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -192.0f);
            }

            // High Jump / Pole Vault Crossbar Vertical Sag Micrometer Dial Indicator Stand (Master 3D)
            var standPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Deflection_Dial_Stand_3D.fbx");
            if (standPrefab != null)
            {
                var standObj = PrefabUtility.InstantiatePrefab(standPrefab, apparatusGroup.transform) as GameObject;
                standObj.name = "Crossbar_Deflection_Dial_Stand";
                standObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -28.5f);
            }

            // 12-Channel SMPTE Tactical Hybrid Fiber Snake Rolling Cable Reel Drum (Master 3D)
            var drumPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_12Ch_Fiber_Snake_Drum_3D.fbx");
            if (drumPrefab != null)
            {
                var drumObj = PrefabUtility.InstantiatePrefab(drumPrefab, root.transform) as GameObject;
                drumObj.name = "MixedZone_12Ch_Fiber_Snake_Drum";
                drumObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 154.0f);
            }

            // Soleus Postural Antigravity & High-Compliance Ankle Dynamometer (Master 3D)
            var solPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Soleus_Postural_Dynamometer_3D.fbx");
            if (solPrefab != null)
            {
                var solObj = PrefabUtility.InstantiatePrefab(solPrefab, root.transform) as GameObject;
                solObj.name = "Soleus_Antigravity_Dynamometer";
                solObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -198.0f);
            }

            // High Jump / Pole Vault Crossbar End-Cap Mounting Torque Wrench Calibration Rig (Master 3D)
            var torquePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Torque_Wrench_Rig_3D.fbx");
            if (torquePrefab != null)
            {
                var torqueObj = PrefabUtility.InstantiatePrefab(torquePrefab, apparatusGroup.transform) as GameObject;
                torqueObj.name = "Crossbar_Torque_Wrench_Rig";
                torqueObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -31.5f);
            }

            // 48-Port LEMO 3K.93C SMPTE Hybrid Fiber Master Distribution Rack Cabinet (Master 3D)
            var cabPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_48Port_Fiber_Patch_Cabinet_3D.fbx");
            if (cabPrefab != null)
            {
                var cabObj = PrefabUtility.InstantiatePrefab(cabPrefab, root.transform) as GameObject;
                cabObj.name = "MixedZone_48Port_SMPTE_Cabinet";
                cabObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 158.0f);
            }

            // Plantaris Vestigial Achilles Proprioception & Micro-Strain Dynamometer (Master 3D)
            var planPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Plantaris_Proprioception_Dynamometer_3D.fbx");
            if (planPrefab != null)
            {
                var planObj = PrefabUtility.InstantiatePrefab(planPrefab, root.transform) as GameObject;
                planObj.name = "Plantaris_Proprioception_Dynamometer";
                planObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -204.0f);
            }

            // High Jump / Pole Vault Aerodynamic Polycarbonate Crossbar Wind Deflector Baffle (Master 3D)
            var baffle_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Wind_Deflector_Baffle_3D.fbx");
            if (baffle_2Prefab != null)
            {
                var baffleObj = PrefabUtility.InstantiatePrefab(baffle_2Prefab, apparatusGroup.transform) as GameObject;
                baffleObj.name = "Crossbar_Wind_Deflector_Baffle";
                baffleObj.transform.localPosition = new Vector3(-12.0f, 2.45f, 2.35f);
            }

            // 16-Channel Low-Latency Gigabit Dante/AES67 Redundant Audio Stage Box (Master 3D)
            var dantePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Dante_Audio_StageBox_3D.fbx");
            if (dantePrefab != null)
            {
                var danteObj = PrefabUtility.InstantiatePrefab(dantePrefab, root.transform) as GameObject;
                danteObj.name = "MixedZone_Dante_Audio_StageBox";
                danteObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 162.0f);
            }

            // Popliteus Screw-Home Knee Joint Unlocking & Rotation Dynamometer (Master 3D)
            var popPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Popliteus_KneeUnlock_Dynamometer_3D.fbx");
            if (popPrefab != null)
            {
                var popObj = PrefabUtility.InstantiatePrefab(popPrefab, root.transform) as GameObject;
                popObj.name = "Popliteus_Knee_Unlock_Dynamometer";
                popObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -210.0f);
            }

            // High Jump / Pole Vault 3-Axis Solid-State Ultrasonic Wind Anemometer (Master 3D)
            var anePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Ultrasonic_Anemometer_3D.fbx");
            if (anePrefab != null)
            {
                var aneObj = PrefabUtility.InstantiatePrefab(anePrefab, apparatusGroup.transform) as GameObject;
                aneObj.name = "Crossbar_Ultrasonic_Anemometer";
                aneObj.transform.localPosition = new Vector3(-12.0f, 6.25f, 0.0f);
            }

            // 8-Port Gigabit PoE++ (90W) High-Power Broadcast Robotic Camera Switch (Master 3D)
            var poePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Gigabit_PoE_Switch_3D.fbx");
            if (poePrefab != null)
            {
                var poeObj = PrefabUtility.InstantiatePrefab(poePrefab, root.transform) as GameObject;
                poeObj.name = "MixedZone_Gigabit_PoE_Switch";
                poeObj.transform.localPosition = new Vector3(-45.0f, 0.42f, 158.0f);
            }

            // Flexor Digitorum Longus (FDL) Multi-Digit Claw Traction Dynamometer (Master 3D)
            var fdlPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Flexor_DigitorumLongus_Dynamometer_3D.fbx");
            if (fdlPrefab != null)
            {
                var fdlObj = PrefabUtility.InstantiatePrefab(fdlPrefab, root.transform) as GameObject;
                fdlObj.name = "FDL_MultiDigit_Claw_Dynamometer";
                fdlObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -216.0f);
            }

            // High Jump / Pole Vault 4.5m High-CRI 5600K Crossbar Silhouette LED Illuminator Strip (Master 3D)
            var ledPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_LED_Illuminator_Strip_3D.fbx");
            if (ledPrefab != null)
            {
                var ledObj = PrefabUtility.InstantiatePrefab(ledPrefab, apparatusGroup.transform) as GameObject;
                ledObj.name = "Crossbar_LED_Illuminator_Strip";
                ledObj.transform.localPosition = new Vector3(-12.0f, 2.44f, 0.0f);
            }

            // 24-Port 10Gbps CAT6A Metal Shielded RJ45 Commentary Patch Panel (Master 3D)
            var rjPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_24Port_RJ45_Patch_Panel_3D.fbx");
            if (rjPrefab != null)
            {
                var rjObj = PrefabUtility.InstantiatePrefab(rjPrefab, root.transform) as GameObject;
                rjObj.name = "MixedZone_24Port_RJ45_Patch_Panel";
                rjObj.transform.localPosition = new Vector3(-45.0f, 0.38f, 158.0f);
            }

            // Tibialis Posterior Medial Arch Dynamic Sling & Navicular Dynamometer (Master 3D)
            var tpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Tibialis_Posterior_Dynamometer_3D.fbx");
            if (tpPrefab != null)
            {
                var tpObj = PrefabUtility.InstantiatePrefab(tpPrefab, root.transform) as GameObject;
                tpObj.name = "Tibialis_Posterior_Sling_Dynamometer";
                tpObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -222.0f);
            }

            // High Jump / Pole Vault Crossbar Frictionless 0.98N Quick-Release Drop-Pin Latch (Master 3D)
            var latchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_DropPin_Release_Latch_3D.fbx");
            if (latchPrefab != null)
            {
                var latchObj = PrefabUtility.InstantiatePrefab(latchPrefab, apparatusGroup.transform) as GameObject;
                latchObj.name = "Crossbar_DropPin_Release_Latch";
                latchObj.transform.localPosition = new Vector3(-12.0f, 2.45f, 2.85f);
            }

            // 8-Bay Trackside Official UHF Walkie-Talkie Rapid Desktop Charging Station (Master 3D)
            var walkiePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Walkie_Talkie_Dock_3D.fbx");
            if (walkiePrefab != null)
            {
                var walkieObj = PrefabUtility.InstantiatePrefab(walkiePrefab, root.transform) as GameObject;
                walkieObj.name = "MixedZone_Walkie_Talkie_Dock";
                walkieObj.transform.localPosition = new Vector3(-45.0f, 1.05f, 154.0f);
            }

            // Peroneus Brevis 5th Metatarsal Base Eversion Anchor Dynamometer (Master 3D)
            var pbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Peroneus_Brevis_Dynamometer_3D.fbx");
            if (pbPrefab != null)
            {
                var pbObj = PrefabUtility.InstantiatePrefab(pbPrefab, root.transform) as GameObject;
                pbObj.name = "Peroneus_Brevis_Eversion_Dynamometer";
                pbObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -228.0f);
            }

            // High Jump / Pole Vault Titanium Dual Spirit Bubble Crossbar Inclinometer Jig (Master 3D)
            var incPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Bubble_Inclinometer_Jig_3D.fbx");
            if (incPrefab != null)
            {
                var incObj = PrefabUtility.InstantiatePrefab(incPrefab, apparatusGroup.transform) as GameObject;
                incObj.name = "Crossbar_Bubble_Inclinometer_Jig";
                incObj.transform.localPosition = new Vector3(-12.0f, 2.45f, -3.25f);
            }

            // 32-Channel Real-Time Acoustic Beamforming Audio DSP Engine Rack Matrix (Master 3D)
            var dspPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_32Ch_Audio_DSP_Engine_3D.fbx");
            if (dspPrefab != null)
            {
                var dspObj = PrefabUtility.InstantiatePrefab(dspPrefab, root.transform) as GameObject;
                dspObj.name = "MixedZone_32Ch_Audio_DSP_Engine";
                dspObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 166.0f);
            }

            // Peroneus Tertius Eversion-Dorsiflexion Pre-Strike Posture Dynamometer (Master 3D)
            var ptPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Peroneus_Tertius_Dynamometer_3D.fbx");
            if (ptPrefab != null)
            {
                var ptObj = PrefabUtility.InstantiatePrefab(ptPrefab, root.transform) as GameObject;
                ptObj.name = "Peroneus_Tertius_Posture_Dynamometer";
                ptObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -234.0f);
            }

            // High Jump / Pole Vault Optical Laser Distance Meter Crossbar Ground Center Gauge (Master 3D)
            var laserPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Laser_Distance_Meter_3D.fbx");
            if (laserPrefab != null)
            {
                var laserObj = PrefabUtility.InstantiatePrefab(laserPrefab, apparatusGroup.transform) as GameObject;
                laserObj.name = "Crossbar_Laser_Distance_Meter";
                laserObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 0.0f);
            }

            // 19" 3U Dual HDR Waveform & CIE 1931 Gamut Vectorscope Reference Monitor (Master 3D)
            var wave_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Waveform_Vectorscope_Monitor_3D.fbx");
            if (wave_2Prefab != null)
            {
                var waveObj = PrefabUtility.InstantiatePrefab(wave_2Prefab, root.transform) as GameObject;
                waveObj.name = "MixedZone_Waveform_Vectorscope_Monitor";
                waveObj.transform.localPosition = new Vector3(-45.0f, 1.35f, 158.0f);
            }

            // Vastus Medialis Oblique (VMO) Patellar Centering & Knee Extension Lock Dynamometer (Master 3D)
            var vmoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Vastus_Medialis_Oblique_Dynamometer_3D.fbx");
            if (vmoPrefab != null)
            {
                var vmoObj = PrefabUtility.InstantiatePrefab(vmoPrefab, root.transform) as GameObject;
                vmoObj.name = "VMO_Patellar_Centering_Dynamometer";
                vmoObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -240.0f);
            }

            // High Jump / Pole Vault Frictionless Magnetic Ball-Joint Breakaway Rest Shelf (Master 3D)
            var ballPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Magnetic_BallJoint_Shelf_3D.fbx");
            if (ballPrefab != null)
            {
                var ballObj = PrefabUtility.InstantiatePrefab(ballPrefab, apparatusGroup.transform) as GameObject;
                ballObj.name = "Crossbar_Magnetic_BallJoint_Shelf";
                ballObj.transform.localPosition = new Vector3(-12.0f, 2.45f, -2.85f);
            }

            // 4-Channel Dante Studio Reference Headphone Amplifier Distribution Hub (Master 3D)
            var ampPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_4Ch_Headphone_Amp_Hub_3D.fbx");
            if (ampPrefab != null)
            {
                var ampObj = PrefabUtility.InstantiatePrefab(ampPrefab, root.transform) as GameObject;
                ampObj.name = "MixedZone_4Ch_Headphone_Amp_Hub";
                ampObj.transform.localPosition = new Vector3(-45.0f, 0.35f, 166.0f);
            }

            // Vastus Lateralis Explosive Knee Drive & Lateral Retinacular Dynamometer (Master 3D)
            var vlPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Vastus_Lateralis_Dynamometer_3D.fbx");
            if (vlPrefab != null)
            {
                var vlObj = PrefabUtility.InstantiatePrefab(vlPrefab, root.transform) as GameObject;
                vlObj.name = "Vastus_Lateralis_Drive_Dynamometer";
                vlObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -246.0f);
            }

            // High Jump / Pole Vault Translucent Silicone Vibration-Damping Buffer Pad (Master 3D)
            var bufPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Silicone_Buffer_Pad_3D.fbx");
            if (bufPrefab != null)
            {
                var bufObj = PrefabUtility.InstantiatePrefab(bufPrefab, apparatusGroup.transform) as GameObject;
                bufObj.name = "Crossbar_Silicone_Buffer_Pad";
                bufObj.transform.localPosition = new Vector3(-12.0f, 2.45f, -3.85f);
            }

            // 8-Channel Master Broadcast Talkback Intercom Matrix Station (Master 3D)
            var comPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_8Ch_Intercom_Matrix_3D.fbx");
            if (comPrefab != null)
            {
                var comObj = PrefabUtility.InstantiatePrefab(comPrefab, root.transform) as GameObject;
                comObj.name = "MixedZone_8Ch_Intercom_Matrix";
                comObj.transform.localPosition = new Vector3(-45.0f, 0.31f, 166.0f);
            }

            // Vastus Intermedius Deep Rectilinear Thrust & Articularis Genus Dynamometer (Master 3D)
            var viPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Vastus_Intermedius_Dynamometer_3D.fbx");
            if (viPrefab != null)
            {
                var viObj = PrefabUtility.InstantiatePrefab(viPrefab, root.transform) as GameObject;
                viObj.name = "Vastus_Intermedius_Thrust_Dynamometer";
                viObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -252.0f);
            }

            // High Jump / Pole Vault Self-Lubricating Low-Friction PTFE Teflon End-Cap Glide Bushing (Master 3D)
            var tefPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Teflon_Glide_Bushing_3D.fbx");
            if (tefPrefab != null)
            {
                var tefObj = PrefabUtility.InstantiatePrefab(tefPrefab, apparatusGroup.transform) as GameObject;
                tefObj.name = "Crossbar_Teflon_Glide_Bushing";
                tefObj.transform.localPosition = new Vector3(-12.0f, 2.45f, -4.25f);
            }

            // 8x8 4K/120Hz HDR HDMI/SDI Real-Time Video Routing Matrix Switcher (Master 3D)
            var matPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_8x8_HDMI_Matrix_Hub_3D.fbx");
            if (matPrefab != null)
            {
                var matObj = PrefabUtility.InstantiatePrefab(matPrefab, root.transform) as GameObject;
                matObj.name = "MixedZone_8x8_HDMI_Matrix_Hub";
                matObj.transform.localPosition = new Vector3(-45.0f, 0.26f, 166.0f);
            }

            // Rectus Femoris Bi-Articular Hip-Knee Catapult & Leg Whip Dynamometer (Master 3D)
            var rfPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Rectus_Femoris_Dynamometer_3D.fbx");
            if (rfPrefab != null)
            {
                var rfObj = PrefabUtility.InstantiatePrefab(rfPrefab, root.transform) as GameObject;
                rfObj.name = "Rectus_Femoris_Catapult_Dynamometer";
                rfObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -258.0f);
            }

            // High Jump / Pole Vault Stainless Steel Triangular Fulcrum Crossbar Mass Balance Jig (Master 3D)
            var balPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Center_Mass_Balance_Jig_3D.fbx");
            if (balPrefab != null)
            {
                var balObj = PrefabUtility.InstantiatePrefab(balPrefab, apparatusGroup.transform) as GameObject;
                balObj.name = "Crossbar_Center_Mass_Balance_Jig";
                balObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -1.85f);
            }

            // 16-Port Dual-Redundant SMPTE ST 2110 8K AV-over-IP Managed Broadcast Switch (Master 3D)
            var swPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_16Port_AV_over_IP_Switch_3D.fbx");
            if (swPrefab != null)
            {
                var swObj = PrefabUtility.InstantiatePrefab(swPrefab, root.transform) as GameObject;
                swObj.name = "MixedZone_16Port_AV_over_IP_Switch";
                swObj.transform.localPosition = new Vector3(-45.0f, 0.22f, 166.0f);
            }

            // Tensor Fasciae Latae (TFL) Lateral Pelvic Sling & Trendelenburg Dynamometer (Master 3D)
            var tflPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Tensor_Fasciae_Latae_Dynamometer_3D.fbx");
            if (tflPrefab != null)
            {
                var tflObj = PrefabUtility.InstantiatePrefab(tflPrefab, root.transform) as GameObject;
                tflObj.name = "TFL_Pelvic_Sling_Dynamometer";
                tflObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -264.0f);
            }

            // High Jump / Pole Vault 4.65m Aluminum Waterproof Transport Canister Tube (Master 3D)
            var tube_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Transport_Cylinder_Tube_3D.fbx");
            if (tube_2Prefab != null)
            {
                var tubeObj = PrefabUtility.InstantiatePrefab(tube_2Prefab, apparatusGroup.transform) as GameObject;
                tubeObj.name = "Crossbar_Transport_Cylinder_Tube";
                tubeObj.transform.localPosition = new Vector3(-12.0f, 0.06f, -1.0f);
            }

            // IEEE 1588 PTP / SMPTE ST 2059-2 Atomic GNSS Grandmaster Clock Sync Generator (Master 3D)
            var clockPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_PTP_Grandmaster_Clock_3D.fbx");
            if (clockPrefab != null)
            {
                var clockObj = PrefabUtility.InstantiatePrefab(clockPrefab, root.transform) as GameObject;
                clockObj.name = "MixedZone_PTP_Grandmaster_Clock";
                clockObj.transform.localPosition = new Vector3(-45.0f, 0.18f, 166.0f);
            }

            // Gluteus Medius Dynamic Pelvic Horizontal Lock & Tri-Planar Dynamometer (Master 3D)
            var gmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Gluteus_Medius_Dynamometer_3D.fbx");
            if (gmPrefab != null)
            {
                var gmObj = PrefabUtility.InstantiatePrefab(gmPrefab, root.transform) as GameObject;
                gmObj.name = "Gluteus_Medius_Pelvic_Dynamometer";
                gmObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -270.0f);
            }

            // High Jump / Pole Vault 4.8m Quick-Deploy Replacement Crossbar Mobile Ground Cart (Master 3D)
            var cartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_QuickDeploy_Storage_Cart_3D.fbx");
            if (cartPrefab != null)
            {
                var cartObj = PrefabUtility.InstantiatePrefab(cartPrefab, apparatusGroup.transform) as GameObject;
                cartObj.name = "Crossbar_QuickDeploy_Storage_Cart";
                cartObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -0.15f);
            }

            // 24-Port 100Gbps QSFP28 Core Optical Broadcast Matrix Router Switch (Master 3D)
            var qsfpPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_100Gbps_QSFP28_Optical_Switch_3D.fbx");
            if (qsfpPrefab != null)
            {
                var qsfpObj = PrefabUtility.InstantiatePrefab(qsfpPrefab, root.transform) as GameObject;
                qsfpObj.name = "MixedZone_100Gbps_QSFP28_Optical_Switch";
                qsfpObj.transform.localPosition = new Vector3(-45.0f, 0.14f, 166.0f);
            }

            // Gluteus Maximus Explosive Hip Extension & Pawing Catapult Dynamometer (Master 3D)
            var gmaxPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Gluteus_Maximus_Dynamometer_3D.fbx");
            if (gmaxPrefab != null)
            {
                var gmaxObj = PrefabUtility.InstantiatePrefab(gmaxPrefab, root.transform) as GameObject;
                gmaxObj.name = "Gluteus_Maximus_Catapult_Dynamometer";
                gmaxObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -276.0f);
            }

            // High Jump / Pole Vault Piezoelectric Ultrasonic Vibrational Resonance Tester Cradle (Master 3D)
            var resPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Ultrasonic_Resonance_Tester_3D.fbx");
            if (resPrefab != null)
            {
                var resObj = PrefabUtility.InstantiatePrefab(resPrefab, apparatusGroup.transform) as GameObject;
                resObj.name = "Crossbar_Ultrasonic_Resonance_Tester";
                resObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 0.65f);
            }

            // 3000VA Dual-Redundant Online Double-Conversion Pure Sine UPS Broadcast Unit (Master 3D)
            var upsPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_3000VA_Redundant_UPS_3D.fbx");
            if (upsPrefab != null)
            {
                var upsObj = PrefabUtility.InstantiatePrefab(upsPrefab, root.transform) as GameObject;
                upsObj.name = "MixedZone_3000VA_Redundant_UPS";
                upsObj.transform.localPosition = new Vector3(-45.0f, 0.08f, 166.0f);
            }

            // Iliopsoas Deep Core Hip Flexion & Explosive Knee Lift Dynamometer (Master 3D)
            var ilioPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Iliopsoas_HipFlexor_Dynamometer_3D.fbx");
            if (ilioPrefab != null)
            {
                var ilioObj = PrefabUtility.InstantiatePrefab(ilioPrefab, root.transform) as GameObject;
                ilioObj.name = "Iliopsoas_HipFlexion_Dynamometer";
                ilioObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -282.0f);
            }

            // High Jump / Pole Vault Hydrophobic Nano-Ceramic Sealant Orbital Buffer Rig (Master 3D)
            var nanoPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Nano_Ceramic_Buffer_3D.fbx");
            if (nanoPrefab != null)
            {
                var nanoObj = PrefabUtility.InstantiatePrefab(nanoPrefab, apparatusGroup.transform) as GameObject;
                nanoObj.name = "Crossbar_Nano_Ceramic_Buffer";
                nanoObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 1.45f);
            }

            // 64-Channel Dante Redundant Optical Audio Matrix Switch Router (Master 3D)
            var danteRotPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_64Ch_Dante_Router_3D.fbx");
            if (danteRotPrefab != null)
            {
                var danteRotObj = PrefabUtility.InstantiatePrefab(danteRotPrefab, root.transform) as GameObject;
                danteRotObj.name = "MixedZone_64Ch_Dante_Router";
                danteRotObj.transform.localPosition = new Vector3(-45.0f, 0.04f, 166.0f);
            }

            // Biceps Femoris Long Head Bi-Articular Hamstring Catapult Dynamometer (Master 3D)
            var bflhPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Biceps_Femoris_LongHead_Dynamometer_3D.fbx");
            if (bflhPrefab != null)
            {
                var bflhObj = PrefabUtility.InstantiatePrefab(bflhPrefab, root.transform) as GameObject;
                bflhObj.name = "Biceps_Femoris_LongHead_Dynamometer";
                bflhObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -288.0f);
            }

            // High Jump / Pole Vault 4.5m Carbon Fiber Aerodynamic Stiffening Spine Rig (Master 3D)
            var spinePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Carbon_Spine_Rig_3D.fbx");
            if (spinePrefab != null)
            {
                var spineObj = PrefabUtility.InstantiatePrefab(spinePrefab, apparatusGroup.transform) as GameObject;
                spineObj.name = "Crossbar_Carbon_Spine_Rig";
                spineObj.transform.localPosition = new Vector3(-12.0f, 2.48f, -4.25f);
            }

            // 8-Port Single-Mode ST Optical Teleprompter Video Distribution Unit (Master 3D)
            var promPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_Prompter_Fiber_Hub_3D.fbx");
            if (promPrefab != null)
            {
                var promObj = PrefabUtility.InstantiatePrefab(promPrefab, root.transform) as GameObject;
                promObj.name = "MixedZone_Prompter_Fiber_Hub";
                promObj.transform.localPosition = new Vector3(-45.0f, 0.0f, 166.0f);
            }

            // Semitendinosus Pes Anserinus Medial Knee Lock & Valgus Defense Dynamometer (Master 3D)
            var stPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Semitendinosus_PesAnserinus_Dynamometer_3D.fbx");
            if (stPrefab != null)
            {
                var stObj = PrefabUtility.InstantiatePrefab(stPrefab, root.transform) as GameObject;
                stObj.name = "Semitendinosus_PesAnserinus_Dynamometer";
                stObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -294.0f);
            }

            // World Athletics Certified Trackside Ultrasonic Wind Speed Anemometer Station (Master 3D)
            var wind_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/WorldAthletics_Certified_Ultrasonic_WindGauge_Station_3D.fbx");
            if (wind_2Prefab != null)
            {
                var windObj = PrefabUtility.InstantiatePrefab(wind_2Prefab, root.transform) as GameObject;
                windObj.name = "Trackside_Ultrasonic_WindGauge_Station";
                windObj.transform.localPosition = new Vector3(-38.0f, 0.02f, 0.0f);
            }

            // Trackside Electronic Starting Block Acoustic Transducer Speaker Unit (Master 3D)
            var spkPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Trackside_Electronic_Starting_Block_Speaker_Unit_3D.fbx");
            if (spkPrefab != null)
            {
                var spkObj = PrefabUtility.InstantiatePrefab(spkPrefab, root.transform) as GameObject;
                spkObj.name = "Trackside_Starting_Block_Speaker_Unit";
                spkObj.transform.localPosition = new Vector3(-35.0f, 0.02f, -42.0f);
            }

            // Athlete -110°C Nitrogen Cryotherapy Vapor Recovery Capsule (Master 3D)
            var cryo_3Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Athlete_Recovery_Cryo_Vapor_Chamber_3D.fbx");
            if (cryo_3Prefab != null)
            {
                var cryoObj = PrefabUtility.InstantiatePrefab(cryo_3Prefab, root.transform) as GameObject;
                cryoObj.name = "Athlete_Cryo_Recovery_Chamber";
                cryoObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -302.0f);
            }

            // High Jump / Pole Vault Electronic Vernier Slide Caliper Elevation Gauge (Master 3D)
            var calPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Crossbar_Laser_Vernier_Caliper_3D.fbx");
            if (calPrefab != null)
            {
                var calObj = PrefabUtility.InstantiatePrefab(calPrefab, apparatusGroup.transform) as GameObject;
                calObj.name = "Crossbar_Laser_Vernier_Caliper";
                calObj.transform.localPosition = new Vector3(-12.0f, 0.02f, 2.25f);
            }

            // 32-Channel Wireless IFB In-Ear Presenter Diversity Transmitter (Master 3D)
            var ifbPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/MixedZone_32Ch_Wireless_IFB_Station_3D.fbx");
            if (ifbPrefab != null)
            {
                var ifbObj = PrefabUtility.InstantiatePrefab(ifbPrefab, root.transform) as GameObject;
                ifbObj.name = "MixedZone_32Ch_Wireless_IFB_Station";
                ifbObj.transform.localPosition = new Vector3(-45.0f, -0.04f, 166.0f);
            }

            // Semimembranosus Deep Medial Knee & Posterior Capsule Dynamometer (Master 3D)
            var smPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Semimembranosus_PosteriorCapsule_Dynamometer_3D.fbx");
            if (smPrefab != null)
            {
                var smObj = PrefabUtility.InstantiatePrefab(smPrefab, root.transform) as GameObject;
                smObj.name = "Semimembranosus_PosteriorCapsule_Dynamometer";
                smObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -308.0f);
            }

            // 10,000 FPS Slit-Scan Thermoelectrically Cooled Finish Line Matrix Camera (Master 3D)
            var slitCamPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Olympic_SlitScan_FinishLine_Matrix_Camera_3D.fbx");
            if (slitCamPrefab != null)
            {
                var slitCamObj = PrefabUtility.InstantiatePrefab(slitCamPrefab, root.transform) as GameObject;
                slitCamObj.name = "Olympic_SlitScan_FinishLine_Camera";
                slitCamObj.transform.localPosition = new Vector3(-25.0f, 4.5f, 42.0f);
            }

            // Trackside Dual Infrared Finish Line Beam Reflector Pylon Post (Master 3D)
            var post_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Trackside_Dual_Finish_Beam_Reflector_Post_3D.fbx");
            if (post_2Prefab != null)
            {
                var postObj = PrefabUtility.InstantiatePrefab(post_2Prefab, root.transform) as GameObject;
                postObj.name = "Trackside_Dual_Finish_Beam_Pylon";
                postObj.transform.localPosition = new Vector3(-20.5f, 0.02f, 42.0f);
            }

            // Adductor Longus & Magnus Sagittal Alignment & Pelvic Sling Dynamometer (Master 3D)
            var addPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Adductor_Longus_Magnus_Dynamometer_3D.fbx");
            if (addPrefab != null)
            {
                var addObj = PrefabUtility.InstantiatePrefab(addPrefab, root.transform) as GameObject;
                addObj.name = "Adductor_Pelvic_Sling_Dynamometer";
                addObj.transform.localPosition = new Vector3(-48.0f, 0.02f, -314.0f);
            }

            // 3.6m High-Brightness Trackside LED Ribbon Advertising Perimeter Barrier (Master 3D)
            var led_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_LED_Ribbon_Barrier_3D.fbx");
            if (led_2Prefab != null)
            {
                var ledObj = PrefabUtility.InstantiatePrefab(led_2Prefab, root.transform) as GameObject;
                ledObj.name = "Trackside_LED_Perimeter_Barrier_Unit";
                ledObj.transform.localPosition = new Vector3(-24.5f, 0.02f, 0.0f);
            }

            // 2.85m Elevated Jury & Photo-Finish Chief Referee Observation Tower Platform (Master 3D)
            var juryTowerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Jury_Chief_Referee_Tower_3D.fbx");
            if (juryTowerPrefab != null)
            {
                var juryTowerObj = PrefabUtility.InstantiatePrefab(juryTowerPrefab, root.transform) as GameObject;
                juryTowerObj.name = "Stadium_Jury_Chief_Referee_Tower";
                juryTowerObj.transform.localPosition = new Vector3(-28.0f, 0.02f, 44.0f);
            }

            // Autonomous Infield Electric Javelin / Discus Implement Return Robotic Rover (Master 3D)
            var rover_3Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Robotic_Implement_Return_Rover_3D.fbx");
            if (rover_3Prefab != null)
            {
                var roverObj = PrefabUtility.InstantiatePrefab(rover_3Prefab, root.transform) as GameObject;
                roverObj.name = "Stadium_Infield_Return_Rover";
                roverObj.transform.localPosition = new Vector3(8.5f, 0.02f, -12.0f);
            }

            // Infield High-Pressure Subsurface Pop-Up Turf Irrigation Sprinkler (Master 3D)
            var sprinkPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Subsurface_Sprinkler_PopUp_3D.fbx");
            if (sprinkPrefab != null)
            {
                var sprinkObj = PrefabUtility.InstantiatePrefab(sprinkPrefab, root.transform) as GameObject;
                sprinkObj.name = "Infield_Subsurface_Sprinkler_Unit";
                sprinkObj.transform.localPosition = new Vector3(15.0f, 0.0f, 0.0f);
            }

            // 4.2m High-Speed Curved Rail-Dolly Sprint Tracking Camera Rig (Master 3D)
            var dolly_3Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Rail_Dolly_Camera_Rig_3D.fbx");
            if (dolly_3Prefab != null)
            {
                var dollyObj = PrefabUtility.InstantiatePrefab(dolly_3Prefab, root.transform) as GameObject;
                dollyObj.name = "Stadium_Rail_Dolly_Camera_Rig";
                dollyObj.transform.localPosition = new Vector3(-26.5f, 0.02f, 15.0f);
            }

            // Official World Athletics Call Room Spike Pin & RFID Bib Inspection Desk (Master 3D)
            var deskPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_CallRoom_Spike_Gauge_Desk_3D.fbx");
            if (deskPrefab != null)
            {
                var deskObj = PrefabUtility.InstantiatePrefab(deskPrefab, root.transform) as GameObject;
                deskObj.name = "Stadium_CallRoom_Spike_Inspection_Desk";
                deskObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -125.0f);
            }

            // Infield Electric Ride-On Heavy-Duty Mondo Track Sweeper & Vacuum Vehicle (Master 3D)
            var sweepPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Track_Sweeper_Vehicle_3D.fbx");
            if (sweepPrefab != null)
            {
                var sweepObj = PrefabUtility.InstantiatePrefab(sweepPrefab, root.transform) as GameObject;
                sweepObj.name = "Stadium_Track_Sweeper_Vehicle";
                sweepObj.transform.localPosition = new Vector3(-32.0f, 0.02f, -85.0f);
            }

            // 4.5m High-Tension SkyCam Suspended Cable Winch Truss Tower (Master 3D)
            var skyTowerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_SkyCam_Winch_Tower_3D.fbx");
            if (skyTowerPrefab != null)
            {
                var skyTowerObj = PrefabUtility.InstantiatePrefab(skyTowerPrefab, root.transform) as GameObject;
                skyTowerObj.name = "Stadium_SkyCam_Winch_Tower";
                skyTowerObj.transform.localPosition = new Vector3(-68.0f, 0.02f, 85.0f);
            }

            // 5.4m x 2.4m Mixed Zone Sponsor Step-and-Repeat Media Backdrop Wall (Master 3D)
            var pressWallPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_MixedZone_Press_Backdrop_Wall_3D.fbx");
            if (pressWallPrefab != null)
            {
                var pressWallObj = PrefabUtility.InstantiatePrefab(pressWallPrefab, root.transform) as GameObject;
                pressWallObj.name = "Stadium_MixedZone_Press_Backdrop_Wall";
                pressWallObj.transform.localPosition = new Vector3(-45.0f, 0.02f, 172.0f);
            }

            // Infield Long Jump / Triple Jump Sand Pit Laser Grooming & Compacting Hydrostatic Rover (Master 3D)
            var rakePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_SandPit_Laser_Rake_Vehicle_3D.fbx");
            if (rakePrefab != null)
            {
                var rakeObj = PrefabUtility.InstantiatePrefab(rakePrefab, root.transform) as GameObject;
                rakeObj.name = "Stadium_SandPit_Laser_Rake_Rover";
                rakeObj.transform.localPosition = new Vector3(22.0f, 0.02f, 38.0f);
            }

            // 1.8m Vibration-Isolated Hexagonal Trackside Steadicam Operator Platform Pod (Master 3D)
            var podPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Steadicam_Operator_Pod_3D.fbx");
            if (podPrefab != null)
            {
                var podObj = PrefabUtility.InstantiatePrefab(podPrefab, root.transform) as GameObject;
                podObj.name = "Stadium_Steadicam_Operator_Pod";
                podObj.transform.localPosition = new Vector3(-24.5f, 0.02f, -32.0f);
            }

            // 3.8m Official 3-Tier Olympic Presentation Medal Rostrum Victory Podium (Master 3D)
            var podium_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Olympic_Victory_Podium_3D.fbx");
            if (podium_2Prefab != null)
            {
                var podiumObj = PrefabUtility.InstantiatePrefab(podium_2Prefab, root.transform) as GameObject;
                podiumObj.name = "Stadium_Olympic_Victory_Podium";
                podiumObj.transform.localPosition = new Vector3(0.0f, 0.02f, 0.0f);
            }

            // Infield Dual-Sided Mobile LED Matrix Scoreboard Display Pylon (Master 3D)
            var scorePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Electronic_LED_Scoreboard_Pylon_3D.fbx");
            if (scorePrefab != null)
            {
                var scoreObj = PrefabUtility.InstantiatePrefab(scorePrefab, root.transform) as GameObject;
                scoreObj.name = "Infield_LED_Scoreboard_Pylon";
                scoreObj.transform.localPosition = new Vector3(18.0f, 0.02f, -15.0f);
            }

            // 12.0m Counterbalanced Broadcast Super-Crane Camera Jib System (Master 3D)
            var cranePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_SuperCrane_Camera_Jib_3D.fbx");
            if (cranePrefab != null)
            {
                var craneObj = PrefabUtility.InstantiatePrefab(cranePrefab, root.transform) as GameObject;
                craneObj.name = "Stadium_Broadcast_SuperCrane_Jib";
                craneObj.transform.localPosition = new Vector3(-35.0f, 0.02f, 75.0f);
            }

            // Official World Athletics Field Marshall Inspection & Decision Kiosk (Master 3D)
            var kioskPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Field_Marshall_Inspection_Kiosk_3D.fbx");
            if (kioskPrefab != null)
            {
                var kioskObj = PrefabUtility.InstantiatePrefab(kioskPrefab, root.transform) as GameObject;
                kioskObj.name = "Stadium_Field_Marshall_Kiosk";
                kioskObj.transform.localPosition = new Vector3(-26.0f, 0.02f, -75.0f);
            }

            // Infield Electronic Distance Measurement (EDM) Laser Theodolite Survey Tripod Rig (Master 3D)
            var edmPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_EDM_Theodolite_Tripod_Rig_3D.fbx");
            if (edmPrefab != null)
            {
                var edmObj = PrefabUtility.InstantiatePrefab(edmPrefab, root.transform) as GameObject;
                edmObj.name = "Stadium_EDM_Theodolite_Rig";
                edmObj.transform.localPosition = new Vector3(32.0f, 0.02f, -45.0f);
            }

            // 2.8m 3D Spatial Audio Ambisonic 16-Capsule Microphone Array Tree (Master 3D)
            var micPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Spatial_Audio_Mic_Tree_3D.fbx");
            if (micPrefab != null)
            {
                var micObj = PrefabUtility.InstantiatePrefab(micPrefab, root.transform) as GameObject;
                micObj.name = "Stadium_Spatial_Audio_Mic_Tree";
                micObj.transform.localPosition = new Vector3(-21.5f, 0.02f, 25.0f);
            }

            // Official World Athletics Anti-Doping Authority (AIU) Chaperone Escort Station (Master 3D)
            var dopePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Doping_Control_Escort_Station_3D.fbx");
            if (dopePrefab != null)
            {
                var dopeObj = PrefabUtility.InstantiatePrefab(dopePrefab, root.transform) as GameObject;
                dopeObj.name = "Stadium_Doping_Control_Station";
                dopeObj.transform.localPosition = new Vector3(-38.0f, 0.02f, 160.0f);
            }

            // 8.4m Infield Curved 8K Micro-LED Broadcast Mega-Jumbotron Video Screen Rig (Master 3D)
            var jumbo_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Curved_MegaJumbotron_Rig_3D.fbx");
            if (jumbo_2Prefab != null)
            {
                var jumboObj = PrefabUtility.InstantiatePrefab(jumbo_2Prefab, root.transform) as GameObject;
                jumboObj.name = "Stadium_Infield_MegaJumbotron_Rig";
                jumboObj.transform.localPosition = new Vector3(0.0f, 0.02f, -55.0f);
            }

            // Infield High-Velocity Electric Axial Fan Turbine Track Dew Drying Cart (Master 3D)
            var blowerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Turbine_AirBlower_Cart_3D.fbx");
            if (blowerPrefab != null)
            {
                var blowerObj = PrefabUtility.InstantiatePrefab(blowerPrefab, root.transform) as GameObject;
                blowerObj.name = "Stadium_Turbine_AirBlower_Cart";
                blowerObj.transform.localPosition = new Vector3(-18.5f, 0.02f, -110.0f);
            }

            // Official World Athletics False-Start Piezo-Sensor Calibration Bench (Master 3D)
            var benchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_FalseStart_Transducer_Calibration_Bench_3D.fbx");
            if (benchPrefab != null)
            {
                var benchObj = PrefabUtility.InstantiatePrefab(benchPrefab, root.transform) as GameObject;
                benchObj.name = "Stadium_FalseStart_Calibration_Bench";
                benchObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -118.0f);
            }

            // Infield 10-Hurdle Rapid-Deployment & Tier Stacking Transport Cart (Master 3D)
            var hurdleCartPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Hurdle_Transport_Cart_3D.fbx");
            if (hurdleCartPrefab != null)
            {
                var hurdleCartObj = PrefabUtility.InstantiatePrefab(hurdleCartPrefab, root.transform) as GameObject;
                hurdleCartObj.name = "Stadium_Hurdle_Transport_Cart";
                hurdleCartObj.transform.localPosition = new Vector3(-32.0f, 0.02f, 28.0f);
            }

            // 3.6m Trackside 360-Degree Bullet-Time Volumetric Freeze-Frame Camera Ring (Master 3D)
            var bulletPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_BulletTime_Camera_Ring_3D.fbx");
            if (bulletPrefab != null)
            {
                var bulletObj = PrefabUtility.InstantiatePrefab(bulletPrefab, root.transform) as GameObject;
                bulletObj.name = "Stadium_BulletTime_Camera_Ring";
                bulletObj.transform.localPosition = new Vector3(-23.5f, 0.02f, -18.0f);
            }

            // 532nm Infield Throwing Sector Boundary & Record Limit Laser Projector Rig (Master 3D)
            var laserProjPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Throwing_Laser_Sector_Projector_3D.fbx");
            if (laserProjPrefab != null)
            {
                var laserProjObj = PrefabUtility.InstantiatePrefab(laserProjPrefab, root.transform) as GameObject;
                laserProjObj.name = "Stadium_Laser_Sector_Projector";
                laserProjObj.transform.localPosition = new Vector3(26.0f, 0.02f, -65.0f);
            }

            // Infield Electric Hollow-Tine Turf Core Aeration & Compaction Relief Vehicle (Master 3D)
            var aeratorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Turf_Core_Aerator_Vehicle_3D.fbx");
            if (aeratorPrefab != null)
            {
                var aeratorObj = PrefabUtility.InstantiatePrefab(aeratorPrefab, root.transform) as GameObject;
                aeratorObj.name = "Stadium_Turf_Core_Aerator_Vehicle";
                aeratorObj.transform.localPosition = new Vector3(12.0f, 0.02f, 72.0f);
            }

            // Ultra-Low-Profile Stealth Sprint Ground Track-Cam Buggy (Master 3D)
            var trackCamPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Ground_TrackCam_Buggy_3D.fbx");
            if (trackCamPrefab != null)
            {
                var trackCamObj = PrefabUtility.InstantiatePrefab(trackCamPrefab, root.transform) as GameObject;
                trackCamObj.name = "Stadium_Ground_TrackCam_Buggy";
                trackCamObj.transform.localPosition = new Vector3(-19.8f, 0.02f, 5.0f);
            }

            // 1.85m Trackside Ultrasonic 3D Wind Vector Anemometer & Precision Wind Vane Mast (Master 3D)
            var vanePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Anemometer_WindVane_Mast_3D.fbx");
            if (vanePrefab != null)
            {
                var vaneObj = PrefabUtility.InstantiatePrefab(vanePrefab, root.transform) as GameObject;
                vaneObj.name = "Stadium_Anemometer_WindVane_Mast";
                vaneObj.transform.localPosition = new Vector3(-20.2f, 0.02f, 50.0f);
            }

            // Infield Precision RTK-GPS Laser-Guided Autonomous Line-Marking & Stencil Robot (Master 3D)
            var robotPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Autonomous_LineMarking_Robot_3D.fbx");
            if (robotPrefab != null)
            {
                var robotObj = PrefabUtility.InstantiatePrefab(robotPrefab, root.transform) as GameObject;
                robotObj.name = "Stadium_LineMarking_Robot";
                robotObj.transform.localPosition = new Vector3(-12.5f, 0.02f, -85.0f);
            }

            // Trackside Heavy Pneumatic Studio Pedestal with 1000mm 8K HDR Box-Lens Camera (Master 3D)
            var boxLensPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_1000mm_BoxLens_Pedestal_Rig_3D.fbx");
            if (boxLensPrefab != null)
            {
                var boxLensObj = PrefabUtility.InstantiatePrefab(boxLensPrefab, root.transform) as GameObject;
                boxLensObj.name = "Stadium_1000mm_BoxLens_Pedestal";
                boxLensObj.transform.localPosition = new Vector3(-26.0f, 0.02f, -55.0f);
            }

            // 8-Port Wireless Starter Recall Tone & Block Intercom Headset Flight Case (Master 3D)
            var intercomPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_StartingBlock_FalseStart_Intercom_EarRig_3D.fbx");
            if (intercomPrefab != null)
            {
                var intercomObj = PrefabUtility.InstantiatePrefab(intercomPrefab, root.transform) as GameObject;
                intercomObj.name = "Stadium_StartingBlock_Intercom_EarRig";
                intercomObj.transform.localPosition = new Vector3(-28.0f, 0.02f, -112.0f);
            }

            // 4.5m Trackside Overhead Relay Baton Takeover Exchange Sensor Gate Arch (Master 3D)
            var relayGatePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Relay_Baton_Exchange_Gate_3D.fbx");
            if (relayGatePrefab != null)
            {
                var relayGateObj = PrefabUtility.InstantiatePrefab(relayGatePrefab, root.transform) as GameObject;
                relayGateObj.name = "Stadium_Relay_Exchange_Gate";
                relayGateObj.transform.localPosition = new Vector3(-22.0f, 0.02f, 85.0f);
            }

            // 8.5m Infield Motorized Pole Vault Pit Heavy-Duty Rolling Weather Canopy Cover (Master 3D)
            var pvCanopyPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_PoleVault_Canopy_Rolling_Cover_3D.fbx");
            if (pvCanopyPrefab != null)
            {
                var pvCanopyObj = PrefabUtility.InstantiatePrefab(pvCanopyPrefab, root.transform) as GameObject;
                pvCanopyObj.name = "Stadium_PoleVault_Rolling_Canopy";
                pvCanopyObj.transform.localPosition = new Vector3(32.0f, 0.02f, 15.0f);
            }

            // Official World Athletics Field Marshall Optical Corner-Cube EDM Prism Pole Staff (Master 3D)
            var prismStaffPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Field_Marshall_Prism_Pole_Staff_3D.fbx");
            if (prismStaffPrefab != null)
            {
                var prismStaffObj = PrefabUtility.InstantiatePrefab(prismStaffPrefab, root.transform) as GameObject;
                prismStaffObj.name = "Stadium_EDM_Prism_Staff";
                prismStaffObj.transform.localPosition = new Vector3(38.0f, 0.02f, -38.0f);
            }

            // 35m High-Reach Heavy-Duty Hydraulic Cherry-Picker Floodlight Tower Maintenance Boom Lift (Master 3D)
            var boomLiftPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Hydraulic_CherryPicker_BoomLift_3D.fbx");
            if (boomLiftPrefab != null)
            {
                var boomLiftObj = PrefabUtility.InstantiatePrefab(boomLiftPrefab, root.transform) as GameObject;
                boomLiftObj.name = "Stadium_Hydraulic_BoomLift_Vehicle";
                boomLiftObj.transform.localPosition = new Vector3(-65.0f, 0.02f, -88.0f);
            }

            // 4-Point High-Speed Cable-Suspended SpiderCam 3D Carbon Flight Head & Gimbal (Master 3D)
            var spiderCamPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_SpiderCam_Gimbal_Head_3D.fbx");
            if (spiderCamPrefab != null)
            {
                var spiderCamObj = PrefabUtility.InstantiatePrefab(spiderCamPrefab, root.transform) as GameObject;
                spiderCamObj.name = "Stadium_SpiderCam_Flight_Head";
                spiderCamObj.transform.localPosition = new Vector3(0.0f, 18.5f, 0.0f);
            }

            // Official World Athletics Spike Needle Pyramid Taper Optical Comparator Shadowgraph Bench (Master 3D)
            var taperBenchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Spike_Needle_Taper_Micrometer_Bench_3D.fbx");
            if (taperBenchPrefab != null)
            {
                var taperBenchObj = PrefabUtility.InstantiatePrefab(taperBenchPrefab, root.transform) as GameObject;
                taperBenchObj.name = "Stadium_Spike_Taper_Comparator_Bench";
                taperBenchObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -106.0f);
            }

            // High-Pressure Micro-Droplet Atmospheric Evaporative Misting Fan Cooling Station (Master 3D)
            var mistPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Nitrogen_Misting_Fan_Station_3D.fbx");
            if (mistPrefab != null)
            {
                var mistObj = PrefabUtility.InstantiatePrefab(mistPrefab, root.transform) as GameObject;
                mistObj.name = "Stadium_Misting_Cooling_Station";
                mistObj.transform.localPosition = new Vector3(-25.0f, 0.02f, 55.0f);
            }

            // Infield Circular Diamond Abrasive Concrete Throwing Circle Resurfacing & Polishing Cart (Master 3D)
            var polishPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Throwing_Circle_Polisher_Cart_3D.fbx");
            if (polishPrefab != null)
            {
                var polishObj = PrefabUtility.InstantiatePrefab(polishPrefab, root.transform) as GameObject;
                polishObj.name = "Stadium_Circle_Polisher_Cart";
                polishObj.transform.localPosition = new Vector3(28.0f, 0.02f, -50.0f);
            }

            // Official World Athletics Ultrasonic Wind Gauge Laminar Wind Tunnel Calibration Bench (Master 3D)
            var tunnel_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_WindGauge_Acoustic_Calibration_Tunnel_3D.fbx");
            if (tunnel_2Prefab != null)
            {
                var tunnelObj = PrefabUtility.InstantiatePrefab(tunnel_2Prefab, root.transform) as GameObject;
                tunnelObj.name = "Stadium_WindTunnel_Calibration_Bench";
                tunnelObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -100.0f);
            }

            // 4.2m Linear Low-Profile RGBW Diffuse Ground Infield Takeoff Light Marker Strip (Master 3D)
            var markerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Takeoff_Edge_Light_Marker_3D.fbx");
            if (markerPrefab != null)
            {
                var markerObj = PrefabUtility.InstantiatePrefab(markerPrefab, root.transform) as GameObject;
                markerObj.name = "Stadium_Takeoff_Edge_Light_Marker";
                markerObj.transform.localPosition = new Vector3(22.0f, 0.02f, 25.0f);
            }

            // 12,000 Gauss Rare-Earth Neodymium Infield Turf Magnetic Spike Pin Sweeper Cart (Master 3D)
            var magPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Magnetic_Debris_Collector_Cart_3D.fbx");
            if (magPrefab != null)
            {
                var magObj = PrefabUtility.InstantiatePrefab(magPrefab, root.transform) as GameObject;
                magObj.name = "Stadium_Magnetic_Debris_Sweeper_Cart";
                magObj.transform.localPosition = new Vector3(16.0f, 0.02f, -85.0f);
            }

            // Official World Athletics Rule TR26 Fiberglass Crossbar Elastic Proof Load Rig (Master 3D)
            var proofPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Crossbar_Flexibility_Proof_Rig_3D.fbx");
            if (proofPrefab != null)
            {
                var proofObj = PrefabUtility.InstantiatePrefab(proofPrefab, root.transform) as GameObject;
                proofObj.name = "Stadium_Crossbar_Proof_Rig";
                proofObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -94.0f);
            }

            // Official World Athletics 1.00° Curve Superelevation Digital Inclinometer & Camber Gauge (Master 3D)
            var camberPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Curve_Camber_Inclinometer_3D.fbx");
            if (camberPrefab != null)
            {
                var camberObj = PrefabUtility.InstantiatePrefab(camberPrefab, root.transform) as GameObject;
                camberObj.name = "Stadium_Curve_Camber_Inclinometer";
                camberObj.transform.localPosition = new Vector3(-35.0f, 0.02f, 95.0f);
            }

            // 1,200 L/min Infield Steeplechase Water Jump Hydraulic Filtration & Sand Media Skid (Master 3D)
            var waterSkidPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_WaterJump_Pump_Filtration_Skid_3D.fbx");
            if (waterSkidPrefab != null)
            {
                var waterSkidObj = PrefabUtility.InstantiatePrefab(waterSkidPrefab, root.transform) as GameObject;
                waterSkidObj.name = "Stadium_WaterJump_Pump_Skid";
                waterSkidObj.transform.localPosition = new Vector3(-28.0f, 0.02f, -42.0f);
            }

            // Official World Athletics Throwing Implement Analytical Scale & Centroid Balance Comparator (Master 3D)
            var balance_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Implement_Weight_Balance_Comparator_3D.fbx");
            if (balance_2Prefab != null)
            {
                var balanceObj = PrefabUtility.InstantiatePrefab(balance_2Prefab, root.transform) as GameObject;
                balanceObj.name = "Stadium_Implement_Balance_Comparator";
                balanceObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -88.0f);
            }

            // 200 Bar Heavy-Duty High-Pressure Synthetic Track Hydro-Scrubber Washing Vehicle (Master 3D)
            var hydroScrubberPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_HydroWash_Track_Scrubber_Vehicle_3D.fbx");
            if (hydroScrubberPrefab != null)
            {
                var hydroObj = PrefabUtility.InstantiatePrefab(hydroScrubberPrefab, root.transform) as GameObject;
                hydroObj.name = "Stadium_HydroScrubber_Vehicle";
                hydroObj.transform.localPosition = new Vector3(8.0f, 0.02f, -85.0f);
            }

            // 1.65m Carbon Slit-Scan 10,000 FPS Torso-Dip Finish Line Laser Gate Pylon (Master 3D)
            var torsoDipPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_TorsoDip_SlitScan_Pylon_Rig_3D.fbx");
            if (torsoDipPrefab != null)
            {
                var torsoObj = PrefabUtility.InstantiatePrefab(torsoDipPrefab, root.transform) as GameObject;
                torsoObj.name = "Stadium_TorsoDip_SlitScan_Pylon";
                torsoObj.transform.localPosition = new Vector3(-19.5f, 0.02f, 0.0f);
            }

            // Official World Athletics Rule TR30 20-Micron Takeoff Plasticine Board Laser Profilometer (Master 3D)
            var plasticinePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Plasticine_Indentation_Optical_Scanner_3D.fbx");
            if (plasticinePrefab != null)
            {
                var plasticineObj = PrefabUtility.InstantiatePrefab(plasticinePrefab, root.transform) as GameObject;
                plasticineObj.name = "Stadium_Plasticine_Laser_Scanner";
                plasticineObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -82.0f);
            }

            // 50,000 Lumen Xenon Optical Sync Flash & Wireless RF Multi-Band Starter Gun Beacon Rig (Master 3D)
            var beaconPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Wireless_Starter_Beacon_Rig_3D.fbx");
            if (beaconPrefab != null)
            {
                var beaconObj = PrefabUtility.InstantiatePrefab(beaconPrefab, root.transform) as GameObject;
                beaconObj.name = "Stadium_Starter_Flash_Beacon";
                beaconObj.transform.localPosition = new Vector3(-26.0f, 0.02f, -118.0f);
            }

            // Infield Long Jump / Triple Jump Sand Pit Moisture Injection & Vibrating Compactor Rover (Master 3D)
            var sandRoverPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_SandPit_Moisture_Compactor_3D.fbx");
            if (sandRoverPrefab != null)
            {
                var sandRoverObj = PrefabUtility.InstantiatePrefab(sandRoverPrefab, root.transform) as GameObject;
                sandRoverObj.name = "Stadium_SandPit_Compactor_Rover";
                sandRoverObj.transform.localPosition = new Vector3(-16.0f, 0.02f, 15.0f);
            }

            // Official World Athletics Rule TR33 Javelin Shaft Carbon Flexural Stiffness Rating Machine (Master 3D)
            var javTesterPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Javelin_Vibration_Flex_Rating_Machine_3D.fbx");
            if (javTesterPrefab != null)
            {
                var javTesterObj = PrefabUtility.InstantiatePrefab(javTesterPrefab, root.transform) as GameObject;
                javTesterObj.name = "Stadium_Javelin_Flex_Tester";
                javTesterObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -76.0f);
            }

            // Infield Pulse-Induction Electromagnetic Subsurface Turf Metal Detector Rover (Master 3D)
            var detectorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Autonomous_MetalDetector_Rover_3D.fbx");
            if (detectorPrefab != null)
            {
                var detectorObj = PrefabUtility.InstantiatePrefab(detectorPrefab, root.transform) as GameObject;
                detectorObj.name = "Stadium_Metal_Detector_Rover";
                detectorObj.transform.localPosition = new Vector3(25.0f, 0.02f, -65.0f);
            }

            // Trackside 100 FPS Long-Wave Infrared Cooled FLIR Quantum-Well Thermal Imaging Rig (Master 3D)
            var flir_2Prefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Thermal_FLIR_Camera_Rig_3D.fbx");
            if (flir_2Prefab != null)
            {
                var flirObj = PrefabUtility.InstantiatePrefab(flir_2Prefab, root.transform) as GameObject;
                flirObj.name = "Stadium_FLIR_Thermal_Camera_Rig";
                flirObj.transform.localPosition = new Vector3(-24.0f, 0.02f, -10.0f);
            }

            // Official World Athletics Rule TR5 Shoe Stack Height (20mm) & Carbon Plate Caliper Bench (Master 3D)
            var shoeBenchPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Shoe_StackHeight_CarbonPlate_Caliper_Bench_3D.fbx");
            if (shoeBenchPrefab != null)
            {
                var shoeBenchObj = PrefabUtility.InstantiatePrefab(shoeBenchPrefab, root.transform) as GameObject;
                shoeBenchObj.name = "Stadium_Shoe_StackHeight_Caliper_Bench";
                shoeBenchObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -70.0f);
            }

            // Trackside 500 FPS Downward Micro-Camera Curve Inner Kerb Infringement Pylon (Master 3D)
            var kerbPylonPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Kerb_Infringement_Pylon_3D.fbx");
            if (kerbPylonPrefab != null)
            {
                var kerbObj = PrefabUtility.InstantiatePrefab(kerbPylonPrefab, root.transform) as GameObject;
                kerbObj.name = "Stadium_Kerb_Infringement_Pylon";
                kerbObj.transform.localPosition = new Vector3(-19.8f, 0.02f, 82.0f);
            }

            // Infield Long Jump / Triple Jump Sand Pit Dual-Laser Datum Optical Screed Rover (Master 3D)
            var screedPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_SandPit_Optical_Laser_Screed_3D.fbx");
            if (screedPrefab != null)
            {
                var screedObj = PrefabUtility.InstantiatePrefab(screedPrefab, root.transform) as GameObject;
                screedObj.name = "Stadium_SandPit_Laser_Screed_Rover";
                screedObj.transform.localPosition = new Vector3(-16.0f, 0.02f, 25.0f);
            }

            // Official World Athletics Discus / Hammer Throwing Safety Cage 25kN Load Cell Anchor Rig (Master 3D)
            var cageRigPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Throwing_Cage_Net_Tension_Rig_3D.fbx");
            if (cageRigPrefab != null)
            {
                var cageObj = PrefabUtility.InstantiatePrefab(cageRigPrefab, root.transform) as GameObject;
                cageObj.name = "Stadium_Throwing_Cage_Anchor_Rig";
                cageObj.transform.localPosition = new Vector3(35.0f, 0.02f, -48.0f);
            }

            // Infield Electric Javelin / Hammer Spear Divot Plugging & Hydraulic Tamp Vehicle (Master 3D)
            var turfPluggerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Turf_Divot_Plugging_Vehicle_3D.fbx");
            if (turfPluggerPrefab != null)
            {
                var turfObj = PrefabUtility.InstantiatePrefab(turfPluggerPrefab, root.transform) as GameObject;
                turfObj.name = "Stadium_Turf_Divot_Plugging_Vehicle";
                turfObj.transform.localPosition = new Vector3(25.0f, 0.02f, -75.0f);
            }

            // 15,000 Nit Tri-Color (RGB) Track Laser Ghost Pacer & World Record Avatar Projector (Master 3D)
            var laserProjectorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Pacing_Laser_Matrix_Projector_3D.fbx");
            if (laserProjectorPrefab != null)
            {
                var laserObj = PrefabUtility.InstantiatePrefab(laserProjectorPrefab, root.transform) as GameObject;
                laserObj.name = "Stadium_Laser_Ghost_Pacer_Projector";
                laserObj.transform.localPosition = new Vector3(-24.0f, 0.02f, 25.0f);
            }

            // Official World Athletics Starter Gun Acoustic Waveform Peak Decibel Calibrator Bench (Master 3D)
            var gunCalibratorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Starter_Gun_Acoustic_Calibrator_Bench_3D.fbx");
            if (gunCalibratorPrefab != null)
            {
                var gunObj = PrefabUtility.InstantiatePrefab(gunCalibratorPrefab, root.transform) as GameObject;
                gunObj.name = "Stadium_Starter_Gun_Calibrator_Bench";
                gunObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -64.0f);
            }

            // High-Speed Magnetic Linear Cable-Rail Sprint Pacing Luminaire Shuttle Buggy (Master 3D)
            var pacingShuttlePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Trackside_Pacing_CableRail_Buggy_3D.fbx");
            if (pacingShuttlePrefab != null)
            {
                var shuttleObj = PrefabUtility.InstantiatePrefab(pacingShuttlePrefab, root.transform) as GameObject;
                shuttleObj.name = "Stadium_Pacing_CableRail_Shuttle";
                shuttleObj.transform.localPosition = new Vector3(-19.8f, 0.02f, 35.0f);
            }

            // Infield High-Pressure 150-Bar Track Perimeter Drainage Trench Jetting & Slurry Rover (Master 3D)
            var drainageRoverPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Track_Drainage_Jetting_Rover_3D.fbx");
            if (drainageRoverPrefab != null)
            {
                var drainObj = PrefabUtility.InstantiatePrefab(drainageRoverPrefab, root.transform) as GameObject;
                drainObj.name = "Stadium_Drainage_Jetting_Rover";
                drainObj.transform.localPosition = new Vector3(-12.0f, 0.02f, -95.0f);
            }

            // Official World Athletics Rule TR14 20kg Drop-Weight Track Resilience Impact Tester (Master 3D)
            var resilienceTesterPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Track_Surface_Resilience_Pendulum_Tester_3D.fbx");
            if (resilienceTesterPrefab != null)
            {
                var resObj = PrefabUtility.InstantiatePrefab(resilienceTesterPrefab, root.transform) as GameObject;
                resObj.name = "Stadium_Track_Resilience_Tester";
                resObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -58.0f);
            }

            // High-Velocity Centrifugal Fan Track Vortex Sweeper & Rubber Crumb Vacuum Vehicle (Master 3D)
            var vortexPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Infield_Turf_Vortex_Sweeper_Blower_3D.fbx");
            if (vortexPrefab != null)
            {
                var vortexObj = PrefabUtility.InstantiatePrefab(vortexPrefab, root.transform) as GameObject;
                vortexObj.name = "Stadium_Turf_Vortex_Sweeper_Blower";
                vortexObj.transform.localPosition = new Vector3(-4.0f, 0.02f, -85.0f);
            }

            // Trackside 128-Channel Solid-State Volumetric LiDAR 3D Kinematic Pose Tracking Rig (Master 3D)
            var lidarPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Broadcast_Volumetric_LiDAR_Rig_3D.fbx");
            if (lidarPrefab != null)
            {
                var lidarObj = PrefabUtility.InstantiatePrefab(lidarPrefab, root.transform) as GameObject;
                lidarObj.name = "Stadium_Volumetric_LiDAR_Rig";
                lidarObj.transform.localPosition = new Vector3(-24.0f, 0.02f, 45.0f);
            }

            // Official World Athletics Rule TR32 34.92° Throwing Safety Cage Sector Protractor Rig (Master 3D)
            var protractorPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Stadium_Cage_Gate_Wing_Protractor_Rig_3D.fbx");
            if (protractorPrefab != null)
            {
                var protObj = PrefabUtility.InstantiatePrefab(protractorPrefab, root.transform) as GameObject;
                protObj.name = "Stadium_Cage_Gate_Protractor_Rig";
                protObj.transform.localPosition = new Vector3(-42.0f, 0.02f, -52.0f);
            }

            // 6. Lighting: Sun & 4 Mega Floodlight Lattice Towers (Master 3D)
            var sunObj = new GameObject("Directional Light (Sun)");
            sunObj.transform.SetParent(root.transform, false);
            var sun = sunObj.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1.0f, 0.96f, 0.90f);
            sun.intensity = 1.85f;
            sun.shadows = LightShadows.Soft;
            sunObj.transform.rotation = Quaternion.Euler(48f, -28f, 0f);

            var towerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Resources/Models/Master_Stadium_Floodlight_Tower_3D.fbx");
            Vector3[] floodlightPositions = new Vector3[] {
                new Vector3(-78f, 0f, 98f),
                new Vector3(78f, 0f, 98f),
                new Vector3(-78f, 0f, -98f),
                new Vector3(78f, 0f, -98f)
            };
            for (int f = 0; f < 4; f++)
            {
                if (towerPrefab != null)
                {
                    var twr = PrefabUtility.InstantiatePrefab(towerPrefab, root.transform) as GameObject;
                    twr.name = $"Floodlight_Lattice_Tower_{f + 1}";
                    twr.transform.localPosition = floodlightPositions[f];
                }
            }

            CreateFloodlight(root.transform, "Floodlight_NW", new Vector3(-75f, 38f, 95f), Vector3.zero);
            CreateFloodlight(root.transform, "Floodlight_NE", new Vector3(75f, 38f, 95f), Vector3.zero);
            CreateFloodlight(root.transform, "Floodlight_SW", new Vector3(-75f, 38f, -95f), Vector3.zero);
            CreateFloodlight(root.transform, "Floodlight_SE", new Vector3(75f, 38f, -95f), Vector3.zero);

            // 7. Master Directors
            root.AddComponent<RunCyra.Stadium.CinematicOlympicBroadcastDirector>();
            root.AddComponent<RunCyra.Stadium.StadiumSpatialAudioAcousticPhysics>();
            root.AddComponent<RunCyra.Stadium.CallRoomTunnelWalkoutDirector>();
            root.AddComponent<RunCyra.Stadium.OlympicMedalAwardCeremonyDirector>();
            root.AddComponent<RunCyra.Stadium.OlympicFalseStartLaserEngine>();
            root.AddComponent<RunCyra.Stadium.WorldRecordSplitPylonEngine>();
            root.AddComponent<RunCyra.Stadium.RelayHandoverKinematicsEngine>();
            root.AddComponent<RunCyra.Stadium.LaserFinishLineTorsoDipEngine>();
            root.AddComponent<RunCyra.Stadium.OlympicWavelightPacerEngine>();
            root.AddComponent<RunCyra.Stadium.OlympicEvsSuperSlowMoReplayEngine>();
            root.AddComponent<RunCyra.Stadium.LaserGhostAvatarPacerEngine>();
            root.AddComponent<RunCyra.Stadium.ThrowingFieldEdmMeasurementEngine>();
            root.AddComponent<RunCyra.Stadium.InfieldRoboticImplementReturnEngine>();
            root.AddComponent<RunCyra.Stadium.TracksideLedPerimeterLuminanceEngine>();
            root.AddComponent<RunCyra.Stadium.BroadcastRailDollyTrackingEngine>();
            root.AddComponent<RunCyra.Stadium.CallRoomSpikeComplianceEngine>();
            root.AddComponent<RunCyra.Stadium.TrackSweeperFrictionMaintenanceEngine>();
            root.AddComponent<RunCyra.Stadium.SkyCamWinchCablePhysicsEngine>();
            root.AddComponent<RunCyra.Stadium.SandPitLaserGroomingPhysicsEngine>();
            root.AddComponent<RunCyra.Stadium.OlympicPodiumCeremonyOrchestrator>();
            root.AddComponent<RunCyra.Stadium.InfieldFieldEventScoreboardEngine>();
            root.AddComponent<RunCyra.Stadium.BroadcastSuperCraneCinematicEngine>();
            root.AddComponent<RunCyra.Stadium.InfieldEdmTheodoliteBallisticsEngine>();
            root.AddComponent<RunCyra.Stadium.SpatialAudioAmbisonicAcousticEngine>();
            root.AddComponent<RunCyra.Stadium.MegaJumbotronBroadcastEngine>();
            root.AddComponent<RunCyra.Stadium.TrackTurbineAirBlowerPhysicsEngine>();
            root.AddComponent<RunCyra.Stadium.HurdleDeploymentAlignmentEngine>();
            root.AddComponent<RunCyra.Stadium.BulletTimeVolumetricReplayEngine>();
            root.AddComponent<RunCyra.Stadium.BroadcastGroundTrackCamEngine>();
            root.AddComponent<RunCyra.Stadium.UltrasonicWindMatrixValidationEngine>();
            root.AddComponent<RunCyra.Stadium.AutonomousLineMarkingRobotEngine>();
            root.AddComponent<RunCyra.Stadium.BroadcastBoxLensAtmosphericEngine>();
            root.AddComponent<RunCyra.Stadium.RelayTakeoverZoneValidationEngine>();
            root.AddComponent<RunCyra.Stadium.PoleVaultFoamPitCanopyEngine>();
            root.AddComponent<RunCyra.Stadium.HydraulicCherryPickerBoomLiftEngine>();
            root.AddComponent<RunCyra.Stadium.SpiderCamCatenaryFlightDynamicsEngine>();
            root.AddComponent<RunCyra.Stadium.TracksideEvaporativeMistingEngine>();
            root.AddComponent<RunCyra.Stadium.ThrowingCircleFrictionEngine>();
            root.AddComponent<RunCyra.Stadium.TurfMagneticDebrisExtractionEngine>();
            root.AddComponent<RunCyra.Stadium.CrossbarElasticDeflectionEngine>();
            root.AddComponent<RunCyra.Stadium.TrackCurveCamberCentripetalEngine>();
            root.AddComponent<RunCyra.Stadium.SteeplechaseWaterJumpFiltrationEngine>();
            root.AddComponent<RunCyra.Stadium.TrackHydroWashFrictionEngine>();
            root.AddComponent<RunCyra.Stadium.PlasticineFoulProfilometryEngine>();
            root.AddComponent<RunCyra.Stadium.WirelessStarterBeaconFlashEngine>();
            root.AddComponent<RunCyra.Stadium.SandPitMoistureCompactionEngine>();
            root.AddComponent<RunCyra.Stadium.SubsurfaceMetalDetectorRadarEngine>();
            root.AddComponent<RunCyra.Stadium.BroadcastFlirThermalImagingEngine>();
            root.AddComponent<RunCyra.Stadium.InnerKerbLaneInfringementEngine>();
            root.AddComponent<RunCyra.Stadium.ThrowingCageNetDynamicImpactEngine>();
            root.AddComponent<RunCyra.Stadium.InfieldTurfDivotRepairEngine>();
            root.AddComponent<RunCyra.Stadium.TracksideLaserGhostPacerProjectionEngine>();
            root.AddComponent<RunCyra.Stadium.TracksideCableRailPacerEngine>();
            root.AddComponent<RunCyra.Stadium.TrackSurfaceViscoelasticResilienceEngine>();
            root.AddComponent<RunCyra.Stadium.VolumetricLidarPoseReconstructionEngine>();
            root.AddComponent<RunCyra.Stadium.ThrowingCageSafetySectorGeometryEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryMocapDiagnosticEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratorySplitBeltForcePlateEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryIsokineticDynamometerEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryCryotherapyVasoconstrictionEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryHighDensityEmgEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryDexaBodyCompositionEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryNirsMuscleOxygenationEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryAltitudeHypoxiaEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryTmsCorticospinalEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryFootscanInsoleOptimizationEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryBrainwaveFlowStateEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryTmgContractilityEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryOpticalAnthropometryEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryHrvHemodynamicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryVisualReactionSaccadeEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryRespiratoryGasKineticsEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryIntramuscularMuapEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryFootwearAeroDragEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryFascialShockwaveEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryLaserDopplerPerfusionEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryBiodexPosturalBalanceEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryShoeCarbonPlateFeaEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryStressEcgElectrophysiologyEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryContinuousGlucoseLactateEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryPneumaticCryoCompressionEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryPhotobiomodulationAtpEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryEndocrineHormonalEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryReactiveStrengthIndexEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryThermalThermographyEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryPhosphocreatineNmrEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryAcousticMmgDelayEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryMarkerlessMocapAiEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryShearWaveElastographyEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryLbnbBaroreflexEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryGenomicActn3AceEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryCoreTemperaturePrecoolingEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryBioimpedanceBisFluidEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryMuscleOxygenCompartmentEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryVibroacousticGammaEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratorySmartInsolePressureEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryHyperbaricOxygenHbotEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryHighDensityGridEmgEngine>();
            root.AddComponent<RunCyra.Biomechanics.LaboratoryCentrifugalVestibularVorEngine>();
            root.AddComponent<RunCyra.Biomechanics.AerodynamicSmokeStreaklineEngine>();
            root.AddComponent<RunCyra.Biomechanics.HydrotherapyColdShockRecoveryEngine>();
            root.AddComponent<RunCyra.Biomechanics.AthletePackStrideCollisionEngine>();
            root.AddComponent<RunCyra.Biomechanics.ResistedSprintTetherDynamicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.HighJumpFlopKinematicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.MuscleFasciclePennationEngine>();
            root.AddComponent<RunCyra.Biomechanics.DiscusHammerAerodynamicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.JavelinPitchYawFlightDynamicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.PoleVaultCarbonBendingEngine>();
            root.AddComponent<RunCyra.Biomechanics.OpticalStrideKinematicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.ShotPutRotationalBiomechanicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.HammerThrowCentrifugalCableEngine>();
            root.AddComponent<RunCyra.Biomechanics.LongJumpTakeoffFlightEngine>();
            root.AddComponent<RunCyra.Biomechanics.TripleJumpThreePhaseKinematicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.AchillesViscoelasticHysteresisEngine>();
            root.AddComponent<RunCyra.Biomechanics.CrossbarVibrationResonanceEngine>();
            root.AddComponent<RunCyra.Biomechanics.SteeplechaseWaterJumpHydrodynamicsEngine>();
            root.AddComponent<RunCyra.Biomechanics.HighJumpPlantOptimumTrajectoryEngine>();
            root.AddComponent<RunCyra.Biomechanics.TricepsSuraeRfdExplosiveForceEngine>();
            root.AddComponent<RunCyra.Biomechanics.MetatarsalFirstRayPropulsionEngine>();
            root.AddComponent<RunCyra.Biomechanics.CurveSprintingAsymmetricTorqueEngine>();
            root.AddComponent<RunCyra.Biomechanics.SubtalarAnkleJointStabilityEngine>();
            root.AddComponent<RunCyra.Biomechanics.FootarchElasticStrainEnergyEngine>();
            root.AddComponent<RunCyra.Biomechanics.CalcanealFatPadViscoelasticEngine>();
            root.AddComponent<RunCyra.Biomechanics.FlexorHallucisLongusGripEngine>();
            root.AddComponent<RunCyra.Biomechanics.PeroneusLongusCuboidLockEngine>();
            root.AddComponent<RunCyra.Biomechanics.TibialisAnteriorPretensionEngine>();
            root.AddComponent<RunCyra.Biomechanics.QuadratusPlantaeVectorAlignmentEngine>();
            root.AddComponent<RunCyra.Biomechanics.PlantarLumbricalsExtensionEngine>();
            root.AddComponent<RunCyra.Biomechanics.DorsalInterosseiArchRigidityEngine>();
            root.AddComponent<RunCyra.Biomechanics.PlantarInterosseiLeverLockEngine>();
            root.AddComponent<RunCyra.Biomechanics.FlexorDigitorumBrevisTrussEngine>();
            root.AddComponent<RunCyra.Biomechanics.AbductorHallucisArchPillarEngine>();
            root.AddComponent<RunCyra.Biomechanics.AbductorDigitiMinimiRigidityEngine>();
            root.AddComponent<RunCyra.Biomechanics.FlexorDigitiMinimiLockEngine>();
            root.AddComponent<RunCyra.Biomechanics.AdductorHallucisMetatarsalTieEngine>();
            root.AddComponent<RunCyra.Biomechanics.FlexorHallucisBrevisSesamoidEngine>();
            root.AddComponent<RunCyra.Biomechanics.OpponensDigitiMinimiCuppingEngine>();
            root.AddComponent<RunCyra.Biomechanics.ExtensorDigitorumBrevisElevationEngine>();
            root.AddComponent<RunCyra.Biomechanics.ExtensorHallucisBrevisClearanceEngine>();
            root.AddComponent<RunCyra.Biomechanics.GastrocnemiusMedialRecoilEngine>();
            root.AddComponent<RunCyra.Biomechanics.GastrocnemiusLateralStabilizationEngine>();
            root.AddComponent<RunCyra.Biomechanics.SoleusAntigravityStiffeningEngine>();
            root.AddComponent<RunCyra.Biomechanics.PlantarisProprioceptiveSpindleEngine>();
            root.AddComponent<RunCyra.Biomechanics.PopliteusKneeUnlockingEngine>();
            root.AddComponent<RunCyra.Biomechanics.FlexorDigitorumLongusGripEngine>();
            root.AddComponent<RunCyra.Biomechanics.TibialisPosteriorArchSlingEngine>();
            root.AddComponent<RunCyra.Biomechanics.PeroneusBrevisEversionAnchorEngine>();
            root.AddComponent<RunCyra.Biomechanics.PeroneusTertiusPostureEngine>();
            root.AddComponent<RunCyra.Biomechanics.VastusMedialisPatellarLockEngine>();
            root.AddComponent<RunCyra.Biomechanics.VastusLateralisKneeDriveEngine>();
            root.AddComponent<RunCyra.Biomechanics.VastusIntermediusDeepThrustEngine>();
            root.AddComponent<RunCyra.Biomechanics.RectusFemorisBiArticularCatapultEngine>();
            root.AddComponent<RunCyra.Biomechanics.TensorFasciaeLataePelvicSlingEngine>();
            root.AddComponent<RunCyra.Biomechanics.GluteusMediusPelvicLockEngine>();
            root.AddComponent<RunCyra.Biomechanics.GluteusMaximusHipCatapultEngine>();
            root.AddComponent<RunCyra.Biomechanics.IliopsoasHipDriveEngine>();
            root.AddComponent<RunCyra.Biomechanics.BicepsFemorisLongHeadEngine>();
            root.AddComponent<RunCyra.Biomechanics.SemitendinosusPesAnserinusEngine>();
            root.AddComponent<RunCyra.Biomechanics.SemimembranosusPosteriorCapsuleEngine>();
            root.AddComponent<RunCyra.Biomechanics.AdductorLongusMagnusSlingEngine>();
            root.AddComponent<RunCyra.Rendering.PhotofinishSlitScanPixelReconstructionEngine>();
            root.AddComponent<StadiumAtmosphereDirector>();
            root.AddComponent<StadiumLedRibbonDirector>();
            root.AddComponent<StarterPistolVFX>();
            root.AddComponent<PhotoFinishGateDisplay>();
            root.AddComponent<VictoryCelebrationDirector>();
            root.AddComponent<AthleticAudioAtmosphereDirector>();
            root.AddComponent<CrowdRealismSimulationDirector>();
            root.AddComponent<DynamicTrackWeatherSurface>();
            root.AddComponent<SpatialAcousticDirector>();
            root.AddComponent<AthleteKitVisualDirector>();
            root.AddComponent<AthleticBroadcastHUDDirector>();
            root.AddComponent<SprintKinematicsDirector>();
            root.AddComponent<PhotoFinishReplayDirector>();
            root.AddComponent<OlympicParkSurroundingsDirector>();
            root.AddComponent<CinematicOpticsDirector>();
            root.AddComponent<InfieldMicroDetailDirector>();
            root.AddComponent<VolumetricLightShaftsDirector>();
            root.AddComponent<ProceduralDynamicSkyDirector>();
            root.AddComponent<TrackSurfaceDecalsDirector>();
            root.AddComponent<InfieldTurfDetailRenderer>();
            root.AddComponent<BroadcastLowerThirdDirector>();
            root.AddComponent<StadiumReflectionsMaster>();
            root.AddComponent<FieldApparatusInteractiveDirector>();
            root.AddComponent<SkyDroneCinematicDirector>();
            root.AddComponent<StadiumConcourseAtmosphereDirector>();
            root.AddComponent<AthleticsChalkMarkingsMaster>();
            root.AddComponent<BroadcastWatermarkDirector>();
            root.AddComponent<WindParticleVFXDirector>();
            root.AddComponent<SteeplechaseWaterJumpDirector>();
            root.AddComponent<AthleteBiometricTelemetryDirector>();
            root.AddComponent<VipSkyboxInteriorDirector>();
            root.AddComponent<StadiumPyrotechnicsLaserDirector>();
            root.AddComponent<BroadcastStudioDeskDirector>();
            root.AddComponent<OlympicParkTransitDirector>();
            root.AddComponent<ThrowingCagePhysicsDirector>();
            root.AddComponent<BroadcastSplitScreenDirector>();
            root.AddComponent<AtmosphericCondensationDirector>();
            root.AddComponent<CampusLifeSimulationDirector>();
            root.AddComponent<SpiderCam3DWireDirector>();
            root.AddComponent<StadiumMediaGantryDirector>();
            root.AddComponent<RunCyra.Career.OlympicCareerManager>();
            root.AddComponent<RunCyra.Career.OlympicDisciplineTournamentEngine>();
            root.AddComponent<RunCyra.Career.OlympicBiologicalPassportEngine>();
            root.AddComponent<RunCyra.Networking.GhostTelemetryReplayEngine>();
            root.AddComponent<RunCyra.Economy.ProEquipmentShopManager>();
            root.AddComponent<RunCyra.Analytics.SprintForceVelocityProfiler>();
            root.AddComponent<RunCyra.Runtime.MasterAthleticsGameDirector>();
            root.AddComponent<RunCyra.Visuals.AthletePhotorealismDirector>();
            root.AddComponent<RunCyra.Stadium.StadiumDisciplineWaypointDirector>();
            root.AddComponent<RunCyra.UI.MainCampNavigationHUD>();
            root.AddComponent<RunCyra.Career.BranchingResearchTreeEngine>();
            root.AddComponent<RunCyra.UI.LaboratoryResearchTreeUI>();
            root.AddComponent<RunCyra.UI.LaboratoryHoloScannerDirector>();
            root.AddComponent<RunCyra.UI.ProEquipmentShopUI>();
            root.AddComponent<RunCyra.Economy.SpikeTuningAndSponsorshipManager>();
            root.AddComponent<RunCyra.Economy.WindTunnelAndAuctionManager>();
            root.AddComponent<RunCyra.Economy.FootScanAndVipLoyaltyManager>();
            root.AddComponent<RunCyra.Economy.LaserEngravingAndNanoCoatManager>();
            root.AddComponent<RunCyra.Economy.CarbonPlateFlexAndIaafCertManager>();
            root.AddComponent<RunCyra.Economy.ThermalPrepAndAuctionHouseEngine>();
            root.AddComponent<RunCyra.Economy.LoadoutAndCurrencyExchangeManager>();
            root.AddComponent<RunCyra.Economy.SignatureShoeAndBlackMarketManager>();
            root.AddComponent<RunCyra.Economy.AeroStreamlineAndReputationManager>();
            root.AddComponent<RunCyra.Economy.BundleBuilderAndSeasonPassManager>();
            root.AddComponent<RunCyra.Economy.CncWeightReductionAndEndorsementsManager>();
            root.AddComponent<RunCyra.Biomechanics.BiomechanicalMuscleBulgeEngine>();
            root.AddComponent<RunCyra.Biomechanics.CellularMetabolismAtpEngine>();
            root.AddComponent<RunCyra.Biomechanics.NeuromuscularMotorUnitEngine>();
            root.AddComponent<RunCyra.Biomechanics.NavierStokesAeroVortexEngine>();
            root.AddComponent<RunCyra.Biomechanics.CarbonSpikeStressTensorEngine>();
            root.AddComponent<RunCyra.Biomechanics.AthleteFacialFACSExpressionEngine>();
            root.AddComponent<RunCyra.Biomechanics.ThermodynamicTrackAtmosphereEngine>();
            root.AddComponent<RunCyra.Biomechanics.JavelinGyroscopicAerodynamicsEngine>();
            root.AddComponent<RunCyra.Rendering.DynamicTrackPbrReflectanceEnhancer>();
            root.AddComponent<RunCyra.Rendering.MasterGraphicFidelityOrchestrator>();
            root.AddComponent<RunCyra.Biomechanics.DynamicNeuromuscularFatigueTremorEngine>();
            root.AddComponent<RunCyra.Biomechanics.AtmosphericAirDensityDragMatrix>();
            root.AddComponent<RunCyra.Rendering.TrackSpikeKineticAcousticPhysics>();

            // 8. Main Camera
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                cam.clearFlags = CameraClearFlags.Skybox;
                cam.transform.position = new Vector3(0f, 4.8f, -44f);
                cam.transform.rotation = Quaternion.Euler(11f, 0f, 0f);
                cam.fieldOfView = 52f;
            }

            // 9. Skybox
            var skyMat = AssetDatabase.LoadAssetAtPath<Material>("Assets/Resources/Materials/StadiumSky.mat");
            if (skyMat != null)
            {
                RenderSettings.skybox = skyMat;
                RenderSettings.ambientMode = AmbientMode.Skybox;
                RenderSettings.defaultReflectionMode = DefaultReflectionMode.Skybox;
            }

            EditorSceneManager.MarkSceneDirty(scene);
            EditorSceneManager.SaveScene(scene);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            SceneView.RepaintAll();

            Debug.Log("[StadiumFullAestheticEnricher] ✅ Stadium enriched to full AAA photorealism!");
            EditorUtility.DisplayDialog(
                "✨ Stadium Fully Enriched!",
                "Stadion byl kompletně vybaven:\n\n" +
                "1. Plný 3D model stadionu s 84 řadami sedadel a nosníky.\n" +
                "2. 8dráhový PBR Mondo Tartan s trávníkovým infieldem.\n" +
                "3. Startovní bloky na všech 8 drahách.\n" +
                "4. Doskočiště pro skok do výšky, tyč a pískoviště pro dálku.\n" +
                "5. 4 halogenové reflektory, přirozené slunce a ACES filmový post-processing.\n\n" +
                "Scéna byla uložena!",
                "Perfektní"
            );
        }

        private static void CreateFloodlight(Transform parent, string name, Vector3 pos, Vector3 target)
        {
            var tower = new GameObject(name);
            tower.transform.SetParent(parent, false);
            tower.transform.localPosition = pos;
            tower.transform.LookAt(target);

            var light = tower.AddComponent<Light>();
            light.type = LightType.Spot;
            light.color = new Color(0.92f, 0.95f, 1.0f);
            light.intensity = 2.2f;
            light.range = 140f;
            light.spotAngle = 60f;
            light.shadows = LightShadows.Soft;

            var beamObj = new GameObject($"{name}_VolumetricBeam");
            beamObj.transform.SetParent(tower.transform, false);
            var beam = beamObj.AddComponent<RunCyra.Rendering.ProceduralVolumetricFloodlightBeams>();
            beam.SetupBeam();
        }
    }
}
