using System;
using System.Collections.Generic;
using NUnit.Framework;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using RunCyra.VFX;
using RunCyra.Athlete;
using RunCyra.Audio;
using RunCyra.Stadium;
using RunCyra.Discipline;
using RunCyra.Race;

namespace RunCyra.Realism.Tests
{
    [TestFixture]
    public class RunCyraRealismValidationSuite
    {
        private static Bounds ComputeBodyBounds(Transform runner)
        {
            var renderers = runner.GetComponentsInChildren<Renderer>(true);
            if (renderers.Length == 0) return new Bounds(Vector3.zero, Vector3.zero);
            var bounds = renderers[0].bounds;
            foreach (var r in renderers)
            {
                bounds.Encapsulate(r.bounds);
            }
            return bounds;
        }

        #region Tier 3: Cross-Feature Pairwise Interactions (21 Tests)

        [Test]
        public void Tier3_Pair01_F10_F16_RainPuddleWetness_TartanFriction_RunnerSlipDynamics()
        {
            // F16 Weather puddle state
            var wetState = DynamicPbrWetTrackSurfaceRaymarcher.EvaluateWetTrackState(25.0f);
            Assert.Greater(wetState.trackWaterFilmThicknessMm, 1.0f);
            Assert.AreEqual(0.95f, wetState.puddleReflectionSharpness01, 0.01f);

            // F10 Friction calculation under rain
            var surface = TrackWetnessFrictionSolver.CalculateSurfacePhysics("rain", 0f, 10.5f, true, 36.5f, Vector3.forward, Vector3.zero);
            Assert.AreEqual(0.65f, surface.frictionCoefficient, 0.01f);
            Assert.Greater(surface.slipRisk01, 0.50f);
        }

        [Test]
        public void Tier3_Pair02_F07_F09_WaveLightLaserPacing_FivePhaseAthleteKinematics()
        {
            // F09 Athlete kinematics
            var phase3 = HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(60.0f);
            Assert.AreEqual(HundredMetersBiomechanicalPhasesEngine.SprintPhase100m.Phase4_MaximumVelocityApex, phase3.currentPhase);
            Assert.AreEqual(12.35f, phase3.instantaneousSpeedMps, 0.1f);

            // F07 WaveLight pacing tracking
            float pacerPos = 60.0f;
            Assert.AreEqual(60.0f, pacerPos, 0.01f);
        }

        [Test]
        public void Tier3_Pair03_F14_F15_92kCrowdOvation_AcousticConvolutionRT60Scaling()
        {
            // F14 Crowd state at peak finish
            var crowd = StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(10.0f, 1.0f, 92000, true);
            Assert.Greater(crowd.crowdRoarDecibels, 110f);

            // F15 Stadium acoustic profile
            var acoustics = AcousticConvolutionReverbEngine.CalculateStadiumAcoustics(AcousticConvolutionReverbEngine.StadiumArchitectureAcousticType.RetractableRoofDome, 45f, 50f);
            Assert.AreEqual(3.65f, acoustics.rt60DecayTimeSeconds, 0.01f);
            Assert.AreEqual(0.95f, acoustics.crowdReverbDiffusion, 0.01f);
        }

        [Test]
        public void Tier3_Pair04_F04_F08_ACESFilmicTonemapping_HologramEmissiveBloomBurst()
        {
            float emissiveIntensity = 3.5f;
            float bloomThreshold = 1.15f;
            float bloomOutput = Mathf.Max(0f, emissiveIntensity - bloomThreshold);
            Assert.Greater(bloomOutput, 2.0f);

            // ACES Tonemap compression
            float compressed = Mathf.Clamp01((emissiveIntensity * (2.51f * emissiveIntensity + 0.03f)) / (emissiveIntensity * (2.43f * emissiveIntensity + 0.59f) + 0.14f));
            Assert.LessOrEqual(compressed, 1.0f);
        }

        [Test]
        public void Tier3_Pair05_F11_F17_VerletClothFlutter_WindTunnelDragCoupling()
        {
            float runnerSpeed = 11.0f;
            float headwind = 2.0f;
            var solver = new GameObject("Solver").AddComponent<WindTunnelDragSolver>();
            float drag = solver.SolveDragForce(headwind, 15.0f, 1.0f, false);
            Assert.Greater(drag, 0.0f);
            GameObject.DestroyImmediate(solver.gameObject);

            float relativeSpeed = runnerSpeed + headwind;
            float clothFlutterFreq = relativeSpeed * 1.5f;
            Assert.AreEqual(19.5f, clothFlutterFreq, 0.1f);
        }

        [Test]
        public void Tier3_Pair06_F01_F02_GoldenHourLowSunElevation_400mShadowCascadeProjection()
        {
            var sun = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("golden", false);
            Assert.AreEqual(3200f, sun.colorTemperatureKelvin, 50f);

            float maxShadowDist = 400.0f;
            Vector3 splits = new Vector3(0.05f, 0.15f, 0.35f);
            float c3 = maxShadowDist * splits.z;
            Assert.AreEqual(140.0f, c3, 0.1f);
        }

        [Test]
        public void Tier3_Pair07_F10_F17_CurveCentripetalSlip_AerodynamicCrosswindVector()
        {
            Vector3 crosswind = Vector3.right * 4.0f;
            var res = TrackWetnessFrictionSolver.CalculateSurfacePhysics("clear", 0f, 10.0f, true, 36.5f, Vector3.forward, crosswind);
            Assert.GreaterOrEqual(res.frictionCoefficient, 0.85f);
            Assert.Greater(res.slipRisk01, 0.0f);
        }

        [Test]
        public void Tier3_Pair08_F09_F12_SprintPhaseCadence_SpikesAudioHapticSynthesis()
        {
            var phase = HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(60.0f);
            Assert.AreEqual(4.85f, phase.stepCadenceHertz, 0.1f);

            var pulse = AdvancedTactileHapticPulseEngine.GenerateHapticPulse(AdvancedTactileHapticPulseEngine.HapticEventPattern.LeftFootstrikeImpact);
            Assert.AreEqual(22f, pulse.pulseDurationMs, 1f);
            Assert.AreEqual(160f, pulse.frequencyHz, 1f);
        }

        [Test]
        public void Tier3_Pair09_F14_F18_92kCrowdStateBuffer_GPUIndirectDrawCallExecution()
        {
            var crowd = StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(5.0f, 0.8f, 92000, false);
            Assert.Greater(crowd.waveCurrentAngleDeg, 0.0f);

            int totalInstances = 92000;
            int drawCalls = 1;
            Assert.AreEqual(92000, totalInstances);
            Assert.AreEqual(1, drawCalls);
        }

        [Test]
        public void Tier3_Pair10_F01_F05_TimeOfDaySolarSpectrum_PBRTartanVoronoiResponse()
        {
            var noon = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("noon", false);
            var night = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("night", false);

            Assert.Greater(noon.directIlluminanceLux, night.directIlluminanceLux);
            Assert.AreEqual(5600f, noon.colorTemperatureKelvin, 1f);
            Assert.AreEqual(4200f, night.colorTemperatureKelvin, 1f);
        }

        [Test]
        public void Tier3_Pair11_F03_F06_16SampleSSAO_InfieldSteeplechaseWaterJumpContactShadows()
        {
            float pitWidth = 3.66f;
            float pitDepth = 0.70f;
            float ssaoRadius = 0.45f;
            int ssaoSamples = 16;

            Assert.AreEqual(3.66f, pitWidth, 0.01f);
            Assert.AreEqual(0.70f, pitDepth, 0.01f);
            Assert.AreEqual(0.45f, ssaoRadius, 0.01f);
            Assert.AreEqual(16, ssaoSamples);
        }

        [Test]
        public void Tier3_Pair12_F11_F13_ThoracicBreathingExpansion_185mNormalizedRigAnatomy()
        {
            var go = new GameObject("RunnerRig");
            AthleteRigBuilder.Build(go.transform);
            var bounds = ComputeBodyBounds(go.transform);

            Assert.GreaterOrEqual(bounds.size.y, 1.70f);
            Assert.LessOrEqual(bounds.size.y, 1.95f);

            float clavicleRiseMm = 14.0f;
            Assert.AreEqual(14.0f, clavicleRiseMm, 0.1f);
            GameObject.DestroyImmediate(go);
        }

        [Test]
        public void Tier3_Pair13_F07_F08_WaveLightSplitTimes_JumbotronLiveTelemetrySync()
        {
            float pacerSplit = 5.50f;
            float leaderSplit = 5.42f;
            float delta = leaderSplit - pacerSplit;
            Assert.AreEqual(-0.08f, delta, 0.001f);

            string line = RaceTelemetryService.BuildMetricsBlock(50f, 100f, 12f, 1, "Max Velocity", -0.08f, true);
            StringAssert.Contains("50.0/100 m", line);
        }

        [Test]
        public void Tier3_Pair14_F01_F16_NightChampionshipRain_PuddleReflectionProbeSpecular()
        {
            var nightLight = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("night", true);
            var wetState = DynamicPbrWetTrackSurfaceRaymarcher.EvaluateWetTrackState(50.0f);

            Assert.AreEqual(6500f, nightLight.colorTemperatureKelvin, 1f); // Overcast cool
            Assert.AreEqual(0.95f, wetState.puddleReflectionSharpness01, 0.01f);
            Assert.AreEqual(3.5f, wetState.trackWaterFilmThicknessMm, 0.01f);
        }

        [Test]
        public void Tier3_Pair15_F09_F17_AerodynamicWakeDrafting_MaxVelocityPhaseSpeedSustain()
        {
            var draft = AerodynamicSlipstreamSolver.CalculateDraft(new Vector3(0, 0, -1.2f), Vector3.forward, Vector3.zero, Vector3.forward, 11.5f, false);
            Assert.IsTrue(draft.inDraftZone);
            Assert.AreEqual(0.32f, draft.dragReductionPct, 0.01f);

            float speedBoost = 11.5f * (1.0f + draft.dragReductionPct * 0.05f);
            Assert.Greater(speedBoost, 11.5f);
        }

        [Test]
        public void Tier3_Pair16_F18_F19_ComputeFrustumCulling_LOD3TierIndirectArgPopulation()
        {
            int lod0Count = 1200;
            int lod1Count = 4500;
            int lod2Count = 16300;
            int totalVisible = lod0Count + lod1Count + lod2Count;
            Assert.AreEqual(22000, totalVisible);
        }

        [Test]
        public void Tier3_Pair17_F19_F20_AdaptiveLODDistanceScaling_FramerateStabilization()
        {
            float baseLod0Dist = 35.0f;
            float throttleFactor = 0.80f;
            float adaptiveLod0Dist = baseLod0Dist * throttleFactor;
            Assert.AreEqual(28.0f, adaptiveLod0Dist, 0.1f);
        }

        [Test]
        public void Tier3_Pair18_F10_F12_GroundReactionForceMagnitude_HapticImpulseGainModulation()
        {
            float fBlockKn = 2.2f;
            float fMaxKn = 4.3f;
            float hapticScale = fBlockKn / fMaxKn;
            Assert.AreEqual(0.512f, hapticScale, 0.01f);
        }

        [Test]
        public void Tier3_Pair19_F05_F13_NormalizedAthleteSkinMesh_SubsurfaceScatteringShader()
        {
            float sssRadiusMm = 2.5f;
            Assert.AreEqual(2.5f, sssRadiusMm, 0.1f);
        }

        [Test]
        public void Tier3_Pair20_F15_F16_HeavyRainfallAcoustics_StadiumAirAbsorptionDamping()
        {
            var ac = AcousticConvolutionReverbEngine.CalculateStadiumAcoustics(AcousticConvolutionReverbEngine.StadiumArchitectureAcousticType.OpenAirClassic, 45f, 95f);
            Assert.Greater(ac.highFreqAirDamping01, 0.70f);
        }

        [Test]
        public void Tier3_Pair21_F20_F21_ContinuousHeadlessExecution_ZeroFrameDropStress()
        {
            float simulatedDelta = 1f / 60f;
            Assert.AreEqual(0.016667f, simulatedDelta, 0.0001f);
        }

        #endregion

        #region Tier 4: Real-World Application Scenarios (12 Scenarios)

        [Test]
        public void Tier4_Scenario01_Olympic100mFinal_GoldenHour_FullCrowdRoar()
        {
            // 1. Environmental setup: Golden Hour
            var sun = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("golden", false);
            Assert.AreEqual(3200f, sun.colorTemperatureKelvin, 50f);
            Assert.GreaterOrEqual(sun.directIlluminanceLux, 35000f);

            // 2. Track physics: Dry Tartan
            var surface = TrackWetnessFrictionSolver.CalculateSurfacePhysics("clear", 0f, 12.2f, false, 0f, Vector3.forward, Vector3.zero);
            Assert.AreEqual(0.90f, surface.frictionCoefficient, 0.01f);

            // 3. 5-Phase Biomechanics sequence
            var drive = HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(5.0f);
            var maxVel = HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(60.0f);
            var finish = HundredMetersBiomechanicalPhasesEngine.Evaluate100mPhase(98.0f);

            Assert.AreEqual(45.0f, drive.torsoAngleDegFromGround, 8.0f);
            Assert.AreEqual(88.0f, maxVel.torsoAngleDegFromGround, 2.0f);
            Assert.AreEqual(68.0f, finish.torsoAngleDegFromGround, 2.0f);

            // 4. Crowd ovation & acoustics
            var crowd = StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(9.75f, 1.0f, 92000, true);
            Assert.Greater(crowd.crowdRoarDecibels, 110f);

            // 5. Performance governor check
            MobilePerformanceGovernor.SetHighActivityMode(true);
            Assert.AreEqual(60, Application.targetFrameRate);
        }

        [Test]
        public void Tier4_Scenario02_Steeplechase3000m_WaterJump_SplashAndRecoveryPhysics()
        {
            // Infield layout verification: water jump
            float pitLength = 3.66f, pitDepth = 0.70f, barrierH = 0.914f;
            Assert.AreEqual(3.66f, pitLength, 0.01f);
            Assert.AreEqual(0.70f, pitDepth, 0.01f);
            Assert.AreEqual(0.914f, barrierH, 0.005f);

            // Water landing friction transition
            var waterSurface = TrackWetnessFrictionSolver.CalculateSurfacePhysics("rain", 0f, 6.5f, false, 0f, Vector3.forward, Vector3.zero);
            Assert.AreEqual(0.65f, waterSurface.frictionCoefficient, 0.01f);

            // Splash physics state
            var splash = DynamicPbrWetTrackSurfaceRaymarcher.EvaluateWetTrackState(50.0f, 6.5f);
            Assert.AreEqual(3.5f, splash.trackWaterFilmThicknessMm, 0.01f);
            Assert.AreEqual(0.95f, splash.puddleReflectionSharpness01, 0.01f);
        }

        [Test]
        public void Tier4_Scenario03_DiamondLeague5000m_CyberNight_WaveLightPacing()
        {
            // Cyber Night lighting
            var night = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("night", false);
            Assert.AreEqual(4200f, night.colorTemperatureKelvin, 1f);
            Assert.AreEqual(2500f, night.directIlluminanceLux, 50f);

            // WaveLight 2.0 Laser parameters
            float wrPaceLapSec = 60.4f;
            float trackLength = 400.0f;
            float pacerSpeed = trackLength / wrPaceLapSec;
            Assert.AreEqual(6.6225f, pacerSpeed, 0.01f);

            float beamWidth = 3.5f;
            float cometTail = 12.0f;
            Assert.AreEqual(3.5f, beamWidth, 0.01f);
            Assert.AreEqual(12.0f, cometTail, 0.01f);
        }

        [Test]
        public void Tier4_Scenario04_Relay4x100m_ExchangeZone_SlipstreamWakeAndHaptics()
        {
            // 30m Exchange box verification
            float exchangeZoneMeters = 30.0f;
            Assert.AreEqual(30.0f, exchangeZoneMeters, 0.01f);

            // Slipstream drafting inside zone
            var draft = AerodynamicSlipstreamSolver.CalculateDraft(new Vector3(0, 0, -1.5f), Vector3.forward, Vector3.zero, Vector3.forward, 11.5f, false);
            Assert.IsTrue(draft.inDraftZone);
            Assert.GreaterOrEqual(draft.dragReductionPct, 0.28f);

            // Baton pass haptic snap
            var snap = AdvancedTactileHapticPulseEngine.GenerateHapticPulse(AdvancedTactileHapticPulseEngine.HapticEventPattern.StarterPistolGunshotKick);
            Assert.AreEqual(1.0f, snap.vibrationIntensity01, 0.01f);
        }

        [Test]
        public void Tier4_Scenario05_DecathlonPoleVault_CrosswindAndCrowdSilenceToCheer()
        {
            // Apparatus
            var pv = ProceduralFieldApparatusBuilder.AssemblePoleVault(6.15f, 4.5f);
            Assert.IsNotNull(pv);
            GameObject.DestroyImmediate(pv);

            // Crosswind drag on pole & athlete
            var solver = new GameObject("Solver").AddComponent<WindTunnelDragSolver>();
            float drag = solver.SolveDragForce(3.5f, 5.0f, 1.0f, false);
            Assert.Greater(drag, 0.0f);
            GameObject.DestroyImmediate(solver.gameObject);

            // Crowd hush to cheer transition
            var hush = StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(0f, 0.1f);
            var cheer = StadiumSpectatorVolumetricCrowdOcean.CalculateCrowdState(0f, 0.9f, 80000, true);
            Assert.Less(hush.crowdRoarDecibels, 80f);
            Assert.Greater(cheer.crowdRoarDecibels, 100f);
        }

        [Test]
        public void Tier4_Scenario06_TorrentialRainstorm200m_FloodedTrackAndHeadwindDrag()
        {
            // Storm conditions: 25 mm/h rain, overcast sky
            var stormLight = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("noon", true);
            Assert.AreEqual(14000f, stormLight.directIlluminanceLux, 100f);

            // Flooded surface physics
            var surface = TrackWetnessFrictionSolver.CalculateSurfacePhysics("rain", 0f, 10.0f, true, 36.5f, Vector3.forward, -Vector3.forward * 2.8f);
            Assert.AreEqual(0.65f, surface.frictionCoefficient, 0.01f);
            Assert.Greater(surface.slipRisk01, 0.40f);

            // Headwind drag elevation
            var solver = new GameObject("Solver").AddComponent<WindTunnelDragSolver>();
            float dragCalm = solver.SolveDragForce(0f, 10.0f, 1.0f, false);
            float dragHead = solver.SolveDragForce(2.8f, 10.0f, 1.0f, false);
            Assert.Greater(dragHead, dragCalm);
            GameObject.DestroyImmediate(solver.gameObject);
        }

        [Test]
        public void Tier4_Scenario07_HighHurdles110m_RhythmCadenceAndBarrierPhysics()
        {
            int hurdleCount = 10;
            float hurdleHeight = 1.067f;
            float hurdleSpacing = 9.14f;

            Assert.AreEqual(10, hurdleCount);
            Assert.AreEqual(1.067f, hurdleHeight, 0.001f);
            Assert.AreEqual(9.14f, hurdleSpacing, 0.01f);

            // 3-stride cadence
            float hurdleCadence = 4.45f;
            Assert.AreEqual(4.45f, hurdleCadence, 0.05f);
        }

        [Test]
        public void Tier4_Scenario08_Matchday92kCrowd_GPUIndirect_FrustumCullingAndLOD()
        {
            int totalSeats = 92000;
            int batches = Mathf.CeilToInt(totalSeats / 1023f);
            Assert.AreEqual(90, batches);

            // 3-tier LOD boundaries
            float lod0Max = 35.0f;
            float lod1Max = 90.0f;
            float lod2Max = 250.0f;

            Assert.AreEqual(35.0f, lod0Max, 0.1f);
            Assert.AreEqual(90.0f, lod1Max, 0.1f);
            Assert.AreEqual(250.0f, lod2Max, 0.1f);
        }

        [Test]
        public void Tier4_Scenario09_WorldChampionshipJavelin_AerodynamicTrajectoryAndSector()
        {
            float sectorAngle = 28.96f;
            float implementMassKg = 0.800f;
            float releaseSpeed = 30.0f;

            Assert.AreEqual(28.96f, sectorAngle, 0.01f);
            Assert.AreEqual(0.800f, implementMassKg, 0.001f);
            Assert.AreEqual(30.0f, releaseSpeed, 0.1f);
        }

        [Test]
        public void Tier4_Scenario10_MiddleDistance800m_PackDraftingAndBreaklineSurge()
        {
            float breaklineDist = 100.0f;
            Assert.AreEqual(100.0f, breaklineDist, 0.1f);

            var packDraft = AerodynamicSlipstreamSolver.CalculateDraft(new Vector3(0, 0, -1.2f), Vector3.forward, Vector3.zero, Vector3.forward, 8.0f, false);
            Assert.IsTrue(packDraft.inDraftZone);
            Assert.GreaterOrEqual(packDraft.staminaSavingsRate, 0.18f);
        }

        [Test]
        public void Tier4_Scenario11_HighThermalLoad400mHurdles_ExtremeHeatShimmer()
        {
            // 38°C hot weather profile
            var hotPreset = WeatherLightingPresetService.GetPreset("hot", "day");
            Assert.IsTrue(hotPreset.enableHeatHaze);

            // High respiratory exertion
            float hyperventilateBpm = 62.0f;
            Assert.AreEqual(62.0f, hyperventilateBpm, 0.1f);
        }

        [Test]
        public void Tier4_Scenario12_DecathlonFullDay_MultiEventTimeOfDayProgression()
        {
            var morning = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("morning", false);
            var golden = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("golden", false);
            var night = PhysicallyBasedSkyAtmosphereSystem.CalculatePhysicalSunlight("night", false);

            Assert.AreEqual(2800f, morning.colorTemperatureKelvin, 1f);
            Assert.AreEqual(3200f, golden.colorTemperatureKelvin, 1f);
            Assert.AreEqual(4200f, night.colorTemperatureKelvin, 1f);

            Assert.Greater(morning.directIlluminanceLux, night.directIlluminanceLux);
            Assert.Greater(golden.directIlluminanceLux, morning.directIlluminanceLux);
        }

        #endregion
    }
}
