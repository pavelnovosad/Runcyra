part of '../gym_anatomy_atlas_screen.dart';

class _AnatomicalBodyPainter extends CustomPainter {
  final double rotationAngle;
  final double rotationAngleX;
  final double cameraScale;
  final double explodeFactor;
  final double animationValue;
  final bool isMale;
  final String selectedMuscle;
  final String selectedSubMuscle;
  final Map<String, double> fatigueLevels;
  final Map<String, double> activeExerciseInfluence;
  final double gaitPhase;
  final String? activeExerciseAnimationKey;
  final double exerciseRepPhase;
  final bool isIsolateMode;
  final int layerMode;
  final bool showHotspots;
  final String? selectedHotspotId;
  final bool showMuscleStriations;
  final bool showGoniometer;
  final bool showNerves;
  final bool showVascular;
  final bool showForceVectors;
  final double peelFactor;
  final bool showCrossSectionSlice;
  final double slicePlaneHeight;
  final bool showCoContractionChains;
  final bool showXRayMode;
  final int contractionMode;
  final double contractionIntensity;
  final bool showTriggerPoints;
  final String? selectedTriggerPointId;
  final String? selectedFascialSling;
  final bool showRomArcs;
  final bool showCartilageSynovia;
  final bool showPedobarography;
  final bool showPulmonaryMesh;
  final bool showLymphaticSystem;
  final bool showThermalCamera;
  final bool showKinematicErrors;
  final bool showCardiacHemodynamics;
  final bool showLactateAcidosis;
  final bool showUltrasoundSonography;
  final bool showMotorUnitRecruitment;
  final bool showLigaments;
  final bool showHydrationElectrolytes;
  final bool showTendonElasticity;
  final bool showProprioceptionSpindles;
  final bool showGlycogenEnergy;
  final bool showCorticalDrive;
  final bool showMitochondriaOxidation;
  final bool showSpineDiscPressure;
  final bool showIntraAbdominalPressure;
  final bool showMicrovascularAngiogenesis;
  final bool showSynapticACh;
  final bool showTitinPassiveElasticity;
  final bool showInterstitialFluid;
  final bool showTrabecularBoneRemodeling;
  final bool showCalciumRyR1SERCA;
  final bool showSatelliteCellsmTOR;
  final bool showCerebrospinalFluid;
  final bool showFascialHyaluronan;
  final bool showEpigeneticsHistones;
  final bool showPerineuronalNets;
  final bool showDermatomesMyotomes;
  final bool showSmO2Nirs;
  final bool showCenterOfMass;
  final bool showAcousticAMG;
  final bool showKinesiotaping;
  final bool showAutophagyLysosomes;
  final bool showEcmIntegrins;
  final bool showMdfEmgFatigue;
  final bool showCollagenCrosslinkingLox;
  final bool showCreatineTransporterSlc6a8;
  final bool showIrisinMyokinesFndc5;
  final List<Map<String, dynamic>> hotspots;

  _AnatomicalBodyPainter({
    required this.rotationAngle,
    required this.rotationAngleX,
    required this.cameraScale,
    required this.explodeFactor,
    required this.animationValue,
    required this.isMale,
    required this.selectedMuscle,
    required this.selectedSubMuscle,
    required this.fatigueLevels,
    required this.activeExerciseInfluence,
    required this.gaitPhase,
    this.activeExerciseAnimationKey,
    required this.exerciseRepPhase,
    this.isIsolateMode = false,
    this.layerMode = 0,
    this.showHotspots = true,
    this.selectedHotspotId,
    this.showMuscleStriations = true,
    this.showGoniometer = true,
    this.showNerves = false,
    this.showVascular = false,
    this.showForceVectors = true,
    this.peelFactor = 0.0,
    this.showCrossSectionSlice = false,
    this.slicePlaneHeight = -0.15,
    this.showCoContractionChains = true,
    this.showXRayMode = false,
    this.contractionMode = 0,
    this.contractionIntensity = 0.65,
    this.showTriggerPoints = false,
    this.selectedTriggerPointId,
    this.selectedFascialSling,
    this.showRomArcs = false,
    this.showCartilageSynovia = false,
    this.showPedobarography = false,
    this.showPulmonaryMesh = false,
    this.showLymphaticSystem = false,
    this.showThermalCamera = false,
    this.showKinematicErrors = false,
    this.showCardiacHemodynamics = false,
    this.showLactateAcidosis = false,
    this.showUltrasoundSonography = false,
    this.showMotorUnitRecruitment = false,
    this.showLigaments = false,
    this.showHydrationElectrolytes = false,
    this.showTendonElasticity = false,
    this.showProprioceptionSpindles = false,
    this.showGlycogenEnergy = false,
    this.showCorticalDrive = false,
    this.showMitochondriaOxidation = false,
    this.showSpineDiscPressure = false,
    this.showIntraAbdominalPressure = false,
    this.showMicrovascularAngiogenesis = false,
    this.showSynapticACh = false,
    this.showTitinPassiveElasticity = false,
    this.showInterstitialFluid = false,
    this.showTrabecularBoneRemodeling = false,
    this.showCalciumRyR1SERCA = false,
    this.showSatelliteCellsmTOR = false,
    this.showCerebrospinalFluid = false,
    this.showFascialHyaluronan = false,
    this.showEpigeneticsHistones = false,
    this.showPerineuronalNets = false,
    this.showDermatomesMyotomes = false,
    this.showSmO2Nirs = false,
    this.showCenterOfMass = false,
    this.showAcousticAMG = false,
    this.showKinesiotaping = false,
    this.showAutophagyLysosomes = false,
    this.showEcmIntegrins = false,
    this.showMdfEmgFatigue = false,
    this.showCollagenCrosslinkingLox = false,
    this.showCreatineTransporterSlc6a8 = false,
    this.showIrisinMyokinesFndc5 = false,
    this.hotspots = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width * 0.5, height * 0.5);

    // Anatomical structure base scale
    final double baseScaleFactor = 80.0;
    final double scale = baseScaleFactor * cameraScale;

    // Define 3D joints/nodes representing the human body
    final double shoulderW = isMale ? 0.65 : 0.48;
    final double hipW = isMale ? 0.33 : 0.42;
    final double chestW = isMale ? 0.55 : 0.44;

    // Baseline coordinates
    double headY = 1.4;
    double headX = 0.0;
    double headZ = 0.0;
    double neckY = 1.1;
    double neckX = 0.0;
    double neckZ = 0.0;
    double sternumY = 0.90;
    double sternumX = 0.0;
    double sternumZ = 0.08;
    double clavlY = 1.0;
    double clavlX = -shoulderW * 0.4;
    double clavlZ = 0.05;
    double clavrY = 1.0;
    double clavrX = shoulderW * 0.4;
    double clavrZ = 0.05;

    double shouldlY = 0.95;
    double shouldlX = -shoulderW;
    double shouldlZ = 0.0;
    double shouldrY = 0.95;
    double shouldrX = shoulderW;
    double shouldrZ = 0.0;
    double chestCenY = 0.75;
    double chestCenX = 0.0;
    double chestCenZ = 0.12;
    double chestlY = 0.75;
    double chestlX = -chestW;
    double chestlZ = 0.08;
    double chestrY = 0.75;
    double chestrX = chestW;
    double chestrZ = 0.08;

    double elbowlY = 0.45;
    double elbowlX = -shoulderW - 0.10;
    double elbowlZ = -0.05;
    double elbowrY = 0.45;
    double elbowrX = shoulderW + 0.10;
    double elbowrZ = 0.05;
    double wristlY = 0.0;
    double wristlX = -shoulderW - 0.15;
    double wristlZ = -0.10;
    double wristrY = 0.0;
    double wristrX = shoulderW + 0.15;
    double wristrZ = 0.10;

    double pelvisY = 0.20;
    double pelvisX = 0.0;
    double pelvisZ = 0.0;
    double spineMidY = 0.50;
    double spineMidX = 0.0;
    double spineMidZ = -0.05;
    double spineLowY = 0.35;
    double spineLowX = 0.0;
    double spineLowZ = -0.05;

    double spine1Y = 0.82;
    double spine1X = 0.0;
    double spine1Z = -0.04;
    double spine2Y = 0.72;
    double spine2X = 0.0;
    double spine2Z = -0.05;
    double spine3Y = 0.62;
    double spine3X = 0.0;
    double spine3Z = -0.06;
    double spine4Y = 0.42;
    double spine4X = 0.0;
    double spine4Z = -0.05;
    double spine5Y = 0.28;
    double spine5X = 0.0;
    double spine5Z = -0.04;

    double hiplY = 0.25;
    double hiplX = -hipW;
    double hiplZ = 0.0;
    double hiprY = 0.25;
    double hiprX = hipW;
    double hiprZ = 0.0;

    double kneelY = -0.35;
    double kneelX = -hipW - 0.02;
    double kneelZ = -0.05;
    double kneerY = -0.35;
    double kneerX = hipW + 0.02;
    double kneerZ = 0.05;

    double anklelY = -0.90;
    double anklelX = -hipW - 0.05;
    double anklelZ = -0.10;
    double anklerY = -0.90;
    double anklerX = hipW + 0.05;
    double anklerZ = 0.10;

    double toelY = -0.98;
    double toelX = -hipW - 0.08;
    double toelZ = 0.12;
    double toerY = -0.98;
    double toerX = hipW + 0.08;
    double toerZ = 0.12;

    double rib1lY = 0.85;
    double rib1lX = -chestW * 0.8;
    double rib1lZ = 0.08;
    double rib1rY = 0.85;
    double rib1rX = chestW * 0.8;
    double rib1rZ = 0.08;
    double rib2lY = 0.70;
    double rib2lX = -chestW * 0.9;
    double rib2lZ = 0.09;
    double rib2rY = 0.70;
    double rib2rX = chestW * 0.9;
    double rib2rZ = 0.09;
    double rib3lY = 0.55;
    double rib3lX = -chestW * 0.7;
    double rib3lZ = 0.08;
    double rib3rY = 0.55;
    double rib3rX = chestW * 0.7;
    double rib3rZ = 0.08;

    // Apply exercise animations or running gait kinematics
    if (activeExerciseAnimationKey != null) {
      final double phi = exerciseRepPhase * math.pi * 2;
      final double depth = 0.5 - 0.5 * math.cos(phi); // 0 to 1

      if (activeExerciseAnimationKey == 'quadriceps') {
        // SQUAT: dropping pelvis, knee bending, trunk leaning forward
        pelvisY -= 0.40 * depth;
        spineMidY -= 0.35 * depth;
        spineMidZ += 0.08 * depth;
        spineLowY -= 0.38 * depth;
        spineLowZ += 0.05 * depth;
        spine1Y -= 0.32 * depth;
        spine2Y -= 0.33 * depth;
        spine3Y -= 0.34 * depth;
        spine4Y -= 0.36 * depth;
        spine5Y -= 0.38 * depth;

        headY -= 0.30 * depth;
        headZ += 0.05 * depth;
        neckY -= 0.32 * depth;
        neckZ += 0.05 * depth;
        sternumY -= 0.34 * depth;
        sternumZ += 0.06 * depth;

        hiplY -= 0.40 * depth;
        hiplZ -= 0.22 * depth;
        hiprY -= 0.40 * depth;
        hiprZ -= 0.22 * depth;

        kneelY -= 0.08 * depth;
        kneelZ += 0.18 * depth;
        kneerY -= 0.08 * depth;
        kneerZ += 0.18 * depth;

        // Arms forward for balance
        elbowlY = shouldlY + 0.1;
        elbowlZ += 0.28 * depth;
        elbowrY = shouldrY + 0.1;
        elbowrZ += 0.28 * depth;
        wristlY = shouldlY + 0.15;
        wristlZ += 0.45 * depth;
        wristrY = shouldrY + 0.15;
        wristrZ += 0.45 * depth;
      } else if (activeExerciseAnimationKey == 'hamstrings') {
        // DEADLIFT: hinging forward at hips, flat back
        final double hinge = depth;
        headY -= 0.52 * hinge;
        headZ += 0.55 * hinge;
        neckY -= 0.42 * hinge;
        neckZ += 0.48 * hinge;
        sternumY -= 0.32 * hinge;
        sternumZ += 0.38 * hinge;

        spineMidY -= 0.18 * hinge;
        spineMidZ += 0.28 * hinge;
        spineLowY -= 0.10 * hinge;
        spineLowZ += 0.18 * hinge;
        spine1Y -= 0.36 * hinge;
        spine1Z += 0.38 * hinge;
        spine2Y -= 0.28 * hinge;
        spine2Z += 0.32 * hinge;
        spine3Y -= 0.22 * hinge;
        spine3Z += 0.26 * hinge;

        hiplY -= 0.08 * hinge;
        hiplZ -= 0.18 * hinge;
        hiprY -= 0.08 * hinge;
        hiprZ -= 0.18 * hinge;

        kneelY -= 0.03 * hinge;
        kneelZ += 0.06 * hinge;
        kneerY -= 0.03 * hinge;
        kneerZ += 0.06 * hinge;

        // Hanging arms down
        wristlY = elbowlY - 0.2 * hinge;
        wristlZ += 0.15 * hinge;
        wristrY = elbowrY - 0.2 * hinge;
        wristrZ += 0.15 * hinge;
      } else if (activeExerciseAnimationKey == 'chest') {
        // PUSHUPS: body rotated 90deg, dropping to floor
        // Chest and head drop closer to floor (Z-axis in rotated space)
        sternumZ -= 0.22 * depth;
        chestCenZ -= 0.22 * depth;
        headZ -= 0.22 * depth;
        neckZ -= 0.22 * depth;

        elbowlX = -shoulderW - 0.20 * depth;
        elbowlZ += 0.15 * depth;
        elbowrX = shoulderW + 0.20 * depth;
        elbowrZ += 0.15 * depth;
      } else if (activeExerciseAnimationKey == 'shoulders') {
        // SHOULDER PRESS: raising arms straight up overhead
        elbowlY += 0.32 * depth;
        elbowlX += 0.08 * depth;
        elbowrY += 0.32 * depth;
        elbowrX -= 0.08 * depth;

        wristlY += 0.65 * depth;
        wristlX += 0.05 * depth;
        wristrY += 0.65 * depth;
        wristrX -= 0.05 * depth;
      } else if (activeExerciseAnimationKey == 'back') {
        // PULLUPS: wrists fixed, body rises up
        wristlY = 1.35;
        wristrY = 1.35;
        wristlX = -shoulderW - 0.02;
        wristrX = shoulderW + 0.02;

        double up = depth * 0.40;
        pelvisY += up;
        spineMidY += up;
        spineLowY += up;
        spine1Y += up;
        spine2Y += up;
        spine3Y += up;
        headY += up;
        neckY += up;
        sternumY += up;
        shouldlY += up;
        shouldrY += up;

        elbowlY = shouldlY - 0.38 * (1.0 - depth) - 0.04 * depth;
        elbowrY = shouldrY - 0.38 * (1.0 - depth) - 0.04 * depth;
      }
    } else if (gaitPhase > 0.0) {
      // RUNNING GAIT KINEMATICS
      final double theta = gaitPhase * math.pi * 2;
      final double thetaL = theta;
      final double thetaR = theta + math.pi;

      // Leg joint rotations (Hips, Knees, Ankles, Toes)
      final double hipAngleL = 0.35 * math.sin(thetaL);
      final double hipAngleR = 0.35 * math.sin(thetaR);

      final double kneeAngleL = 0.45 * (math.sin(thetaL - 1.0) + 1.0);
      final double kneeAngleR = 0.45 * (math.sin(thetaR - 1.0) + 1.0);

      // Left leg deformations
      kneelY = hiplY - 0.58 * math.cos(hipAngleL);
      kneelZ = hiplZ + 0.58 * math.sin(hipAngleL);
      anklelY = kneelY - 0.52 * math.cos(hipAngleL - kneeAngleL);
      anklelZ = kneelZ + 0.52 * math.sin(hipAngleL - kneeAngleL);
      toelY = anklelY - 0.08;
      toelZ = anklelZ + 0.20 * math.cos(hipAngleL - kneeAngleL * 0.5);

      // Right leg deformations
      kneerY = hiprY - 0.58 * math.cos(hipAngleR);
      kneerZ = hiprZ + 0.58 * math.sin(hipAngleR);
      anklerY = kneerY - 0.52 * math.cos(hipAngleR - kneeAngleR);
      anklerZ = kneerZ + 0.52 * math.sin(hipAngleR - kneeAngleR);
      toerY = anklerY - 0.08;
      toerZ = anklerZ + 0.20 * math.cos(hipAngleR - kneeAngleR * 0.5);

      // Contralateral Arm swings
      final double armAngleL = -0.32 * math.sin(thetaL);
      final double armAngleR = -0.32 * math.sin(thetaR);
      final double elbowAngleL = 0.48 + 0.28 * math.cos(thetaL);
      final double elbowAngleR = 0.48 + 0.28 * math.cos(thetaR);

      elbowlY = shouldlY - 0.48 * math.cos(armAngleL);
      elbowlZ = shouldlZ + 0.48 * math.sin(armAngleL);
      wristlY = elbowlY - 0.42 * math.cos(armAngleL - elbowAngleL);
      wristlZ = elbowlZ + 0.42 * math.sin(armAngleL - elbowAngleL);

      elbowrY = shouldrY - 0.48 * math.cos(armAngleR);
      elbowrZ = shouldrZ + 0.48 * math.sin(armAngleR);
      wristrY = elbowrY - 0.42 * math.cos(armAngleR - elbowAngleR);
      wristrZ = elbowrZ + 0.42 * math.sin(armAngleR - elbowAngleR);

      // Slight vertical bobbing twice per step
      final double verticalBob = 0.038 * math.sin(theta * 2);
      pelvisY += verticalBob;
      spineMidY += verticalBob;
      spineLowY += verticalBob;
      spine1Y += verticalBob;
      spine2Y += verticalBob;
      spine3Y += verticalBob;
      headY += verticalBob;
      neckY += verticalBob;
      sternumY += verticalBob;
    }

    final Map<String, _Point3D> joints = {
      'head': _Point3D(headX, headY, headZ),
      'neck': _Point3D(neckX, neckY, neckZ),
      'sternum': _Point3D(sternumX, sternumY, sternumZ),
      'clav_L': _Point3D(clavlX, clavlY, clavlZ),
      'clav_R': _Point3D(clavrX, clavrY, clavrZ),
      'should_L': _Point3D(shouldlX, shouldlY, shouldlZ),
      'should_R': _Point3D(shouldrX, shouldrY, shouldrZ),
      'chest_cen': _Point3D(chestCenX, chestCenY, chestCenZ),
      'chest_L': _Point3D(chestlX, chestlY, chestlZ),
      'chest_R': _Point3D(chestrX, chestrY, chestrZ),
      'elbow_L': _Point3D(elbowlX, elbowlY, elbowlZ),
      'elbow_R': _Point3D(elbowrX, elbowrY, elbowrZ),
      'wrist_L': _Point3D(wristlX, wristlY, wristlZ),
      'wrist_R': _Point3D(wristrX, wristrY, wristrZ),
      'pelvis': _Point3D(pelvisX, pelvisY, pelvisZ),
      'spine_mid': _Point3D(spineMidX, spineMidY, spineMidZ),
      'spine_low': _Point3D(spineLowX, spineLowY, spineLowZ),
      'spine_1': _Point3D(spine1X, spine1Y, spine1Z),
      'spine_2': _Point3D(spine2X, spine2Y, spine2Z),
      'spine_3': _Point3D(spine3X, spine3Y, spine3Z),
      'spine_4': _Point3D(spine4X, spine4Y, spine4Z),
      'spine_5': _Point3D(spine5X, spine5Y, spine5Z),
      'hip_L': _Point3D(hiplX, hiplY, hiplZ),
      'hip_R': _Point3D(hiprX, hiprY, hiprZ),
      'knee_L': _Point3D(kneelX, kneelY, kneelZ),
      'knee_R': _Point3D(kneerX, kneerY, kneerZ),
      'ankle_L': _Point3D(anklelX, anklelY, anklelZ),
      'ankle_R': _Point3D(anklerX, anklerY, anklerZ),
      'toe_L': _Point3D(toelX, toelY, toelZ),
      'toe_R': _Point3D(toerX, toerY, toerZ),
      'rib_1_L': _Point3D(rib1lX, rib1lY, rib1lZ),
      'rib_1_R': _Point3D(rib1rX, rib1rY, rib1rZ),
      'rib_2_L': _Point3D(rib2lX, rib2lY, rib2lZ),
      'rib_2_R': _Point3D(rib2rX, rib2rY, rib2rZ),
      'rib_3_L': _Point3D(rib3lX, rib3lY, rib3lZ),
      'rib_3_R': _Point3D(rib3rX, rib3rY, rib3rZ),
    };

    // Connect muscle groups to visual polygons with local depth extrusion offsets (zOffset)
    final List<_MuscleFace> faces = [
      _MuscleFace(
        key: 'chest',
        jointNames: [
          'chest_L',
          'should_L',
          'neck',
          'should_R',
          'chest_R',
          'chest_cen',
        ],
        baseColor: Colors.indigo,
        zOffset: 0.10,
      ),
      _MuscleFace(
        key: 'core',
        jointNames: ['chest_L', 'chest_R', 'hip_R', 'pelvis', 'hip_L'],
        baseColor: Colors.teal,
        zOffset: 0.08,
      ),
      _MuscleFace(
        key: 'back',
        jointNames: [
          'should_L',
          'neck',
          'should_R',
          'chest_R',
          'hip_R',
          'pelvis',
          'hip_L',
          'chest_L',
        ],
        baseColor: Colors.indigo,
        zOffset: -0.10,
      ),
      _MuscleFace(
        key: 'shoulders',
        jointNames: ['should_L', 'chest_L', 'neck'],
        baseColor: Colors.purple,
        zOffset: 0.03,
      ),
      _MuscleFace(
        key: 'shoulders',
        jointNames: ['should_R', 'chest_R', 'neck'],
        baseColor: Colors.purple,
        zOffset: 0.03,
      ),
      _MuscleFace(
        key: 'arms',
        jointNames: ['should_L', 'elbow_L', 'chest_L'],
        baseColor: Colors.blue,
        zOffset: 0.04,
      ),
      _MuscleFace(
        key: 'arms',
        jointNames: ['should_R', 'elbow_R', 'chest_R'],
        baseColor: Colors.blue,
        zOffset: 0.04,
      ),
      _MuscleFace(
        key: 'arms',
        jointNames: ['elbow_L', 'wrist_L', 'should_L'],
        baseColor: Color(0xFF5AC8FA),
        zOffset: 0.02,
      ),
      _MuscleFace(
        key: 'arms',
        jointNames: ['elbow_R', 'wrist_R', 'should_R'],
        baseColor: Color(0xFF5AC8FA),
        zOffset: 0.02,
      ),
      _MuscleFace(
        key: 'quadriceps',
        jointNames: ['hip_L', 'knee_L', 'pelvis'],
        baseColor: Colors.orange,
        zOffset: 0.06,
      ),
      _MuscleFace(
        key: 'quadriceps',
        jointNames: ['hip_R', 'knee_R', 'pelvis'],
        baseColor: Colors.orange,
        zOffset: 0.06,
      ),
      _MuscleFace(
        key: 'glutes',
        jointNames: ['hip_L', 'hip_R', 'pelvis'],
        baseColor: Colors.redAccent,
        zOffset: -0.06,
      ),
      _MuscleFace(
        key: 'hamstrings',
        jointNames: ['hip_L', 'knee_L', 'pelvis'],
        baseColor: Colors.red,
        zOffset: -0.06,
      ),
      _MuscleFace(
        key: 'hamstrings',
        jointNames: ['hip_R', 'knee_R', 'pelvis'],
        baseColor: Colors.red,
        zOffset: -0.06,
      ),
      _MuscleFace(
        key: 'calves',
        jointNames: ['knee_L', 'ankle_L', 'hip_L'],
        baseColor: Colors.amber,
        zOffset: -0.04,
      ),
      _MuscleFace(
        key: 'calves',
        jointNames: ['knee_R', 'ankle_R', 'hip_R'],
        baseColor: Colors.amber,
        zOffset: -0.04,
      ),
      _MuscleFace(
        key: 'neck',
        jointNames: ['neck', 'head', 'should_L'],
        baseColor: Colors.deepPurple,
        zOffset: 0.0,
      ),
      _MuscleFace(
        key: 'neck',
        jointNames: ['neck', 'head', 'should_R'],
        baseColor: Colors.deepPurple,
        zOffset: 0.0,
      ),
      _MuscleFace(
        key: 'adductors',
        jointNames: ['pelvis', 'hip_L', 'knee_L'],
        baseColor: Colors.deepPurpleAccent,
        zOffset: 0.02,
      ),
      _MuscleFace(
        key: 'adductors',
        jointNames: ['pelvis', 'hip_R', 'knee_R'],
        baseColor: Colors.deepPurpleAccent,
        zOffset: 0.02,
      ),
    ];

    // Project joint nodes for skeleton overlay using Y (Yaw) & X (Pitch) rotations + Perspective projection
    final Map<String, Offset> proj = {};
    final Map<String, double> zCoords = {};
    const double cameraD = 4.0; // perspective focal length

    joints.forEach((name, pt) {
      // 1. Yaw Y-rotation
      final double y1 = pt.y;
      final double x1 =
          pt.x * math.cos(rotationAngle) - pt.z * math.sin(rotationAngle);
      final double z1 =
          pt.x * math.sin(rotationAngle) + pt.z * math.cos(rotationAngle);

      // 2. Pitch X-rotation
      final double x2 = x1;
      final double y2 =
          y1 * math.cos(rotationAngleX) - z1 * math.sin(rotationAngleX);
      final double z2 =
          y1 * math.sin(rotationAngleX) + z1 * math.cos(rotationAngleX);

      // 3. Perspective scaling
      final double perspectiveFactor = cameraD / (cameraD + z2);

      final double px = center.dx + x2 * scale * perspectiveFactor;
      final double py = center.dy - y2 * scale * perspectiveFactor;

      proj[name] = Offset(px, py);
      zCoords[name] = z2;
    });

    // 1. Process 3D local faces, rotate Y/X, project with perspective, calculate normals and diffuse light
    final List<_DrawableFace> drawableFaces = [];
    for (final face in faces) {
      // Calculate face average/centroid X to determine outward explosion direction
      double avgLocalX = 0.0;
      for (final name in face.jointNames) {
        avgLocalX += joints[name]!.x;
      }
      avgLocalX /= face.jointNames.length;

      // Determine outward expansion direction vector
      double ex = 0.0;
      double ey = 0.0;
      double ez = 0.0;

      final key = face.key;
      if (key == 'chest') {
        ex = 0.0;
        ey = 0.05;
        ez = 0.35;
      } else if (key == 'core') {
        ex = 0.0;
        ey = -0.05;
        ez = 0.35;
      } else if (key == 'back') {
        ex = 0.0;
        ey = 0.0;
        ez = -0.35;
      } else if (key == 'shoulders') {
        ex = avgLocalX > 0 ? 0.35 : -0.35;
        ey = 0.1;
        ez = 0.1;
      } else if (key == 'arms') {
        ex = avgLocalX > 0 ? 0.45 : -0.45;
        ey = -0.05;
        ez = 0.0;
      } else if (key == 'quadriceps') {
        ex = avgLocalX > 0 ? 0.28 : -0.28;
        ey = -0.05;
        ez = 0.25;
      } else if (key == 'glutes') {
        ex = avgLocalX > 0 ? 0.28 : -0.28;
        ey = -0.05;
        ez = -0.3;
      } else if (key == 'hamstrings') {
        ex = avgLocalX > 0 ? 0.28 : -0.28;
        ey = -0.15;
        ez = -0.25;
      } else if (key == 'adductors') {
        ex = avgLocalX > 0 ? 0.15 : -0.15;
        ey = -0.08;
        ez = 0.10;
      } else if (key == 'calves') {
        ex = avgLocalX > 0 ? 0.25 : -0.25;
        ey = -0.25;
        ez = 0.0;
      } else if (key == 'neck') {
        ex = 0.0;
        ey = 0.25;
        ez = 0.0;
      }

      final List<_Point3D> localVerts = face.jointNames.map((name) {
        final pt = joints[name]!;
        // Shift outwards based on explodeFactor
        final double shiftX = ex * explodeFactor * 0.95;
        final double shiftY = ey * explodeFactor * 0.95;
        final double shiftZ = ez * explodeFactor * 0.95;

        double vx = pt.x + shiftX;
        double vy = pt.y + shiftY;
        double vz = pt.z + shiftZ + face.zOffset * (1.0 - explodeFactor);

        // Dynamic Contraction Kinematics Deformation
        if (key == selectedMuscle && contractionMode > 0) {
          if (contractionMode == 1) {
            // Koncentrická: zkrácení podél délky a hypertrofické příčné vypoulení
            vx += (vx - avgLocalX) * 0.28 * contractionIntensity;
            vz += 0.06 * contractionIntensity;
            vy -= 0.03 * contractionIntensity;
          } else if (contractionMode == 2) {
            // Excentrická: prodloužení podél tahu a zeštíhlení
            vx -= (vx - avgLocalX) * 0.14 * contractionIntensity;
            vy += 0.05 * contractionIntensity;
            vz -= 0.02 * contractionIntensity;
          } else if (contractionMode == 3) {
            // Izometrická: mikrozáchvěv akčních potenciálů
            final double vib =
                0.012 * contractionIntensity * math.sin(animationValue * 40);
            vx += vib;
            vz += 0.04 * contractionIntensity;
          }
        }

        return _Point3D(vx, vy, vz);
      }).toList();

      final List<_Point3D> rotatedVerts = localVerts.map((pt) {
        // Yaw Y-rotation
        final double y1 = pt.y;
        final double x1 =
            pt.x * math.cos(rotationAngle) - pt.z * math.sin(rotationAngle);
        final double z1 =
            pt.x * math.sin(rotationAngle) + pt.z * math.cos(rotationAngle);

        // Pitch X-rotation
        final double x2 = x1;
        final double y2 =
            y1 * math.cos(rotationAngleX) - z1 * math.sin(rotationAngleX);
        final double z2 =
            y1 * math.sin(rotationAngleX) + z1 * math.cos(rotationAngleX);

        return _Point3D(x2, y2, z2);
      }).toList();

      final List<Offset> points = rotatedVerts.map((pt) {
        final double perspectiveFactor = cameraD / (cameraD + pt.z);
        final double px = center.dx + pt.x * scale * perspectiveFactor;
        final double py = center.dy - pt.y * scale * perspectiveFactor;
        return Offset(px, py);
      }).toList();

      // Compute centroid Z coordinate for Painter's Sorting
      double centroidZ = 0.0;
      for (final pt in rotatedVerts) {
        centroidZ += pt.z;
      }
      centroidZ /= rotatedVerts.length;

      // Compute Surface normal vector in rotated space using Cross-Product of first 3 vertices
      double normalZ = 0.0;
      double intensity = 0.45;
      if (rotatedVerts.length >= 3) {
        final v0 = rotatedVerts[0];
        final v1 = rotatedVerts[1];
        final v2 = rotatedVerts[2];

        final double vx = v1.x - v0.x;
        final double vy = v1.y - v0.y;
        final double vz = v1.z - v0.z;

        final double wx = v2.x - v0.x;
        final double wy = v2.y - v0.y;
        final double wz = v2.z - v0.z;

        // Cross product: v x w
        final double nx = vy * wz - vz * wy;
        final double ny = vz * wx - vx * wz;
        final double nz = vx * wy - vy * wx;

        final double len = math.sqrt(nx * nx + ny * ny + nz * nz);
        if (len > 0.0001) {
          final double ux = nx / len;
          final double uy = ny / len;
          final double uz = nz / len;
          normalZ = uz;

          // Light source represented at (0.36, 0.58, 0.73)
          final double lDot = ux * 0.36 + uy * 0.58 + uz * 0.73;
          intensity = 0.20 + 0.80 * lDot.clamp(0.0, 1.0);
        }
      }

      drawableFaces.add(
        _DrawableFace(
          face: face,
          points: points,
          centroidZ: centroidZ,
          normalZ: normalZ,
          intensity: intensity,
        ),
      );
    }

    // 2. Sort polygons from BACK to FRONT (Painter's Algorithm)
    drawableFaces.sort((a, b) => a.centroidZ.compareTo(b.centroidZ));

    // 3. Draw Background circular grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (int i = 0; i < 6; i++) {
      final double y = center.dy - scale * (-1.0 + i * 0.4);
      canvas.drawLine(
        Offset(center.dx - 120, y),
        Offset(center.dx + 120, y),
        gridPaint,
      );
    }
    canvas.drawCircle(center, scale * 1.35, gridPaint);

    // 4. Draw BACK-SIDE HSL particles (rz < 0)
    _drawParticles(canvas, center, scale, rotationAngle, rotationAngleX, true);

    // 5. Draw Depth-Sorted, Cosine-Shaded Muscle Polygons with fiber striations
    for (final df in drawableFaces) {
      final key = df.face.key;
      final points = df.points;
      if (points.isEmpty) continue;

      final bool isSelected = selectedMuscle == key;
      final double fatigue = fatigueLevels[key] ?? 0.0;
      final double exerciseInfluence = activeExerciseInfluence[key] ?? 0.0;

      // Determine muscle color
      Color color = df.face.baseColor;
      if (exerciseInfluence > 0.0) {
        if (exerciseInfluence >= 0.9) {
          color = const Color(0xFFFFD700); // Gold
        } else if (exerciseInfluence >= 0.6) {
          color = const Color(0xFFFF2A85); // Pink
        } else {
          color = const Color(0xFF5AC8FA); // Cyan
        }
      } else if (fatigue > 0.0) {
        color = Color.lerp(
          const Color(0xFF39FF14),
          const Color(0xFFFF2A85),
          fatigue / 100.0,
        )!;
      } else if (isSelected) {
        color = const Color(0xFF5AC8FA);
      }

      if (showThermalCamera) {
        if (isSelected || exerciseInfluence >= 0.8) {
          color = const Color(0xFFFF1744); // 39.2 °C White-Hot/Red
        } else if (exerciseInfluence > 0.0 || fatigue > 0.0) {
          color = const Color(0xFFFF9100); // 38.0 °C Orange
        } else {
          color = const Color(0xFF1A237E); // 35.8 °C Deep blue cold
        }
      }

      // Shaded muscle color based on diffuse Lambertian light
      final shadedColor = Color.lerp(Colors.black, color, df.intensity)!;

      final bool isFront = df.normalZ >= 0.0;
      double baseAlpha = isSelected
          ? 0.55
          : (exerciseInfluence > 0.0 ? 0.38 : (fatigue > 0.0 ? 0.28 : 0.12));

      if (isIsolateMode) {
        if (isSelected) {
          baseAlpha = 0.75;
        } else {
          baseAlpha = 0.03; // ghost transparent
        }
      }

      if (layerMode == 4) {
        // Skeleton mode: muscles transparent
        baseAlpha = 0.02;
      }

      final double fillAlpha = isFront ? baseAlpha : baseAlpha * 0.20;
      final double strokeAlpha = isFront
          ? (isSelected || exerciseInfluence > 0.0
                ? (isIsolateMode ? 1.0 : 0.90)
                : (isIsolateMode ? 0.08 : 0.45))
          : (isSelected || exerciseInfluence > 0.0
                ? 0.30
                : (isIsolateMode ? 0.04 : 0.12));

      final path = Path();
      path.moveTo(points[0].dx, points[0].dy);
      for (int i = 1; i < points.length; i++) {
        path.lineTo(points[i].dx, points[i].dy);
      }
      path.close();

      Color finalFill = shadedColor.withValues(alpha: fillAlpha);
      Color finalStroke = shadedColor.withValues(alpha: strokeAlpha);
      double finalStrokeWidth = isSelected || exerciseInfluence > 0.0
          ? 1.6
          : 0.8;

      if (showXRayMode) {
        finalFill = const Color(
          0xFF80D8FF,
        ).withValues(alpha: isSelected ? 0.40 : (isFront ? 0.12 : 0.04));
        finalStroke = const Color(
          0xFFE1F5FE,
        ).withValues(alpha: isSelected ? 0.95 : (isFront ? 0.55 : 0.18));
        finalStrokeWidth = isSelected ? 2.0 : 0.8;
      } else if (showThermalCamera) {
        finalFill = color.withValues(
          alpha: isSelected ? 0.70 : (isFront ? 0.45 : 0.15),
        );
        finalStroke = color.withValues(
          alpha: isSelected ? 1.0 : (isFront ? 0.75 : 0.25),
        );
      }

      final fillPaint = Paint()
        ..color = finalFill
        ..style = PaintingStyle.fill;

      final strokePaint = Paint()
        ..color = finalStroke
        ..style = PaintingStyle.stroke
        ..strokeWidth = finalStrokeWidth;

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);

      // PREMIUM: Clipped Striated Muscle Fibers (Myofibrils) with glowing action potential signals
      if (isFront && (isSelected || exerciseInfluence > 0.0)) {
        canvas.save();
        canvas.clipPath(path);

        // Drawing active contracting fibers clipped to muscle polygon bounds
        final double pulsate =
            0.35 + 0.15 * math.sin(animationValue * 15 + key.hashCode * 0.1);
        final fiberPaint = Paint()
          ..color = color.withValues(alpha: pulsate)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9;

        final rect = path.getBounds();
        const double fiberSpacing = 5.0;
        final double animShift =
            (animationValue * fiberSpacing * 5) % fiberSpacing;

        // Draw parallel diagonal running muscle fibers
        for (
          double offset = rect.top - rect.width;
          offset < rect.bottom + rect.width;
          offset += fiberSpacing
        ) {
          canvas.drawLine(
            Offset(rect.left, offset + animShift),
            Offset(rect.right, offset + rect.width * 0.6 + animShift),
            fiberPaint,
          );
        }

        // Draw bright glowing action potential pulses moving along myofibril svalová vlákna
        final double pulseOffset = (animationValue * 300) % (rect.width * 2.0);
        final pulsePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..style = PaintingStyle.fill;

        for (
          double offset = rect.top - rect.width;
          offset < rect.bottom + rect.width;
          offset += fiberSpacing * 2.5
        ) {
          final double px = rect.left + pulseOffset;
          final double py = offset + (px - rect.left) * 0.6;
          if (rect.contains(Offset(px, py))) {
            canvas.drawCircle(Offset(px, py), 1.5, pulsePaint);
            canvas.drawCircle(
              Offset(px, py),
              3.5,
              Paint()
                ..color = Colors.white.withValues(alpha: 0.35)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.5,
            );
          }
        }

        canvas.restore();
      }

      // specular neon glow
      if (isSelected && isFront) {
        final textPos = points[points.length ~/ 2];
        final glowPaint = Paint()
          ..color = color.withValues(alpha: 0.15)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0);
        canvas.drawCircle(textPos, 16, glowPaint);
      }
    }

    // 6. Draw Wireframe Skeleton with extra detail (clavicles, sternum, ribs, spine obratle, patella, hand/feet)
    final skeletonPaint = Paint()
      ..color = showXRayMode
          ? const Color(0xFFE1F5FE).withValues(alpha: 0.85)
          : Colors.white.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = showXRayMode ? 1.4 : 0.8;

    void drawSkeletonLine(String from, String to) {
      if (proj.containsKey(from) && proj.containsKey(to)) {
        canvas.drawLine(proj[from]!, proj[to]!, skeletonPaint);
      }
    }

    // Core Skeleton
    drawSkeletonLine('head', 'neck');
    drawSkeletonLine('neck', 'sternum');
    drawSkeletonLine('sternum', 'chest_cen');
    drawSkeletonLine('chest_cen', 'spine_mid');
    drawSkeletonLine('spine_mid', 'spine_low');
    drawSkeletonLine('spine_low', 'pelvis');

    // Spinal vertebrae nodes line
    drawSkeletonLine('neck', 'spine_1');
    drawSkeletonLine('spine_1', 'spine_2');
    drawSkeletonLine('spine_2', 'spine_3');
    drawSkeletonLine('spine_3', 'spine_mid');
    drawSkeletonLine('spine_mid', 'spine_4');
    drawSkeletonLine('spine_4', 'spine_low');
    drawSkeletonLine('spine_low', 'spine_5');
    drawSkeletonLine('spine_5', 'pelvis');

    // Clavicles
    drawSkeletonLine('neck', 'clav_L');
    drawSkeletonLine('neck', 'clav_R');
    drawSkeletonLine('clav_L', 'should_L');
    drawSkeletonLine('clav_R', 'should_R');

    // Rib cage contours
    drawSkeletonLine('sternum', 'rib_1_L');
    drawSkeletonLine('sternum', 'rib_1_R');
    drawSkeletonLine('chest_cen', 'rib_2_L');
    drawSkeletonLine('chest_cen', 'rib_2_R');
    drawSkeletonLine('spine_mid', 'rib_3_L');
    drawSkeletonLine('spine_mid', 'rib_3_R');

    // Arms
    drawSkeletonLine('should_L', 'elbow_L');
    drawSkeletonLine('should_R', 'elbow_R');
    drawSkeletonLine('elbow_L', 'wrist_L');
    drawSkeletonLine('elbow_R', 'wrist_R');

    // Legs
    drawSkeletonLine('pelvis', 'hip_L');
    drawSkeletonLine('pelvis', 'hip_R');
    drawSkeletonLine('hip_L', 'knee_L');
    drawSkeletonLine('hip_R', 'knee_R');
    drawSkeletonLine('knee_L', 'ankle_L');
    drawSkeletonLine('knee_R', 'ankle_R');

    // Toes / Feet
    drawSkeletonLine('ankle_L', 'toe_L');
    drawSkeletonLine('ankle_R', 'toe_R');

    // 7. Draw glowing joint nodes, spinal obratle, knee cap patellas & cyber rings
    final nodePaint = Paint()..style = PaintingStyle.fill;
    proj.forEach((name, pt) {
      if (name.startsWith('rib') ||
          name.startsWith('clav') ||
          name == 'sternum') {
        return;
      }

      final double z = zCoords[name] ?? 0.0;
      final double nodeSize = (name == 'head' ? 5.0 : (z > 0.0 ? 3.0 : 1.5));
      final Color nodeColor = z > 0.0
          ? const Color(0xFF5AC8FA)
          : const Color(0xFF94A3B8).withValues(alpha: 0.4);
      nodePaint.color = nodeColor;

      if (name == 'head') {
        canvas.drawCircle(
          pt,
          6,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(
          pt,
          6,
          Paint()
            ..color = nodeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      } else if (name.startsWith('spine')) {
        // Spinal vertebrae nodes
        canvas.drawCircle(
          pt,
          2.0,
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.5)
            ..style = PaintingStyle.fill,
        );
      } else {
        canvas.drawCircle(pt, nodeSize, nodePaint);
      }

      // Knee cap patella outline
      if (name == 'knee_L' || name == 'knee_R') {
        canvas.drawCircle(
          pt,
          4.5,
          Paint()
            ..color = const Color(0xFFFFD700).withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }

      // Cyber rings on key joints
      if (name == 'elbow_L' ||
          name == 'elbow_R' ||
          name == 'wrist_L' ||
          name == 'wrist_R' ||
          name == 'ankle_L' ||
          name == 'ankle_R') {
        canvas.drawCircle(
          pt,
          4.0,
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.5,
        );
      }
    });

    // ── DRAW GLOWING 3D ORTHOPEDIC LIGAMENTS ──────────────────
    final double calfFatigueVal = fatigueLevels['calves'] ?? 0.0;
    final double quadFatigueVal = fatigueLevels['quadriceps'] ?? 0.0;
    final double gluteFatigueVal = fatigueLevels['glutes'] ?? 0.0;

    final Color achillesColor = Color.lerp(
      const Color(0xFFFF8C00),
      const Color(0xFFFF2A85),
      calfFatigueVal / 100.0,
    )!;
    final achillesPaint = Paint()
      ..color = achillesColor.withValues(
        alpha: 0.85 + 0.15 * math.sin(animationValue * 12),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;

    final Color patellarColor = Color.lerp(
      const Color(0xFFFFD700),
      const Color(0xFFFF2A85),
      quadFatigueVal / 100.0,
    )!;
    final patellarPaint = Paint()
      ..color = patellarColor.withValues(
        alpha: 0.85 + 0.15 * math.sin(animationValue * 10),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final Color itColor = Color.lerp(
      const Color(0xFFBD00FF),
      const Color(0xFFFF2A85),
      gluteFatigueVal / 100.0,
    )!;
    final itPaint = Paint()
      ..color = itColor.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final plantarPaint = Paint()
      ..color = const Color(
        0xFF5AC8FA,
      ).withValues(alpha: 0.85 + 0.15 * math.sin(animationValue * 8))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    // 1. Achilles tendon (Calves bottom to heel/ankle)
    if (proj.containsKey('knee_L') && proj.containsKey('ankle_L')) {
      final knee = proj['knee_L']!;
      final ankle = proj['ankle_L']!;
      final mid = Offset(
        knee.dx * 0.45 + ankle.dx * 0.55,
        knee.dy * 0.45 + ankle.dy * 0.55,
      );
      canvas.drawLine(mid, ankle, achillesPaint);
      canvas.drawLine(
        mid,
        ankle,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    if (proj.containsKey('knee_R') && proj.containsKey('ankle_R')) {
      final knee = proj['knee_R']!;
      final ankle = proj['ankle_R']!;
      final mid = Offset(
        knee.dx * 0.45 + ankle.dx * 0.55,
        knee.dy * 0.45 + ankle.dy * 0.55,
      );
      canvas.drawLine(mid, ankle, achillesPaint);
      canvas.drawLine(
        mid,
        ankle,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 2. Patellar tendon (Across Knee node)
    if (proj.containsKey('knee_L') &&
        proj.containsKey('ankle_L') &&
        proj.containsKey('hip_L')) {
      final knee = proj['knee_L']!;
      final ankle = proj['ankle_L']!;
      final hip = proj['hip_L']!;
      final start = Offset(
        knee.dx + (hip.dx - knee.dx) * 0.12,
        knee.dy + (hip.dy - knee.dy) * 0.12,
      );
      final end = Offset(
        knee.dx + (ankle.dx - knee.dx) * 0.15,
        knee.dy + (ankle.dy - knee.dy) * 0.15,
      );
      canvas.drawLine(start, end, patellarPaint);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
    if (proj.containsKey('knee_R') &&
        proj.containsKey('ankle_R') &&
        proj.containsKey('hip_R')) {
      final knee = proj['knee_R']!;
      final ankle = proj['ankle_R']!;
      final hip = proj['hip_R']!;
      final start = Offset(
        knee.dx + (hip.dx - knee.dx) * 0.12,
        knee.dy + (hip.dy - knee.dy) * 0.12,
      );
      final end = Offset(
        knee.dx + (ankle.dx - knee.dx) * 0.15,
        knee.dy + (ankle.dy - knee.dy) * 0.15,
      );
      canvas.drawLine(start, end, patellarPaint);
      canvas.drawLine(
        start,
        end,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // 3. IT Band (Hip to Knee lateral)
    if (proj.containsKey('hip_L') && proj.containsKey('knee_L')) {
      canvas.drawLine(proj['hip_L']!, proj['knee_L']!, itPaint);
    }
    if (proj.containsKey('hip_R') && proj.containsKey('knee_R')) {
      canvas.drawLine(proj['hip_R']!, proj['knee_R']!, itPaint);
    }

    // 4. Plantar fascia (Under foot: ankle to toe)
    if (proj.containsKey('ankle_L') && proj.containsKey('toe_L')) {
      canvas.drawLine(proj['ankle_L']!, proj['toe_L']!, plantarPaint);
    }
    if (proj.containsKey('ankle_R') && proj.containsKey('toe_R')) {
      canvas.drawLine(proj['ankle_R']!, proj['toe_R']!, plantarPaint);
    }

    // If a sub-muscle is selected, draw a glowing holographic leader pointer!
    if (selectedSubMuscle.isNotEmpty) {
      // Find the centroid of the selected muscle group faces
      double totalPx = 0.0;
      double totalPy = 0.0;
      int ptCount = 0;

      final activeFaces = faces.where((f) => f.key == selectedMuscle).toList();
      for (final f in activeFaces) {
        for (final jointName in f.jointNames) {
          if (proj.containsKey(jointName)) {
            totalPx += proj[jointName]!.dx;
            totalPy += proj[jointName]!.dy;
            ptCount++;
          }
        }
      }

      if (ptCount > 0) {
        final centroid = Offset(totalPx / ptCount, totalPy / ptCount);

        final pointerPaint = Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;

        // Dotted leader line starting from floating card position
        final double textX = center.dx - 110;
        final double textY = center.dy - 90;
        final startPt = Offset(textX, textY);

        canvas.drawLine(
          startPt,
          centroid,
          pointerPaint
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.4)
            ..strokeWidth = 1.25,
        );

        // Draw leader target ring on centroid
        canvas.drawCircle(
          centroid,
          5.0,
          Paint()
            ..color = const Color(0xFF5AC8FA)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        canvas.drawCircle(
          centroid,
          1.5,
          Paint()
            ..color = const Color(0xFF5AC8FA)
            ..style = PaintingStyle.fill,
        );

        // Dynamic pulsating radar target ring overlay
        canvas.drawCircle(
          centroid,
          8.0 + 4.0 * math.sin(animationValue * 12),
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.25)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }
    }

    // ── 10. DRAW NEUROMUSCULAR INNERVATION TREE ──────────────────────────────
    if (showNerves) {
      final nervePaint = Paint()
        ..color = const Color(0xFFFFEA00).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;

      void drawNerveBranch(List<String> jointsPath, String nerveName) {
        final path = Path();
        bool started = false;
        for (final j in jointsPath) {
          if (proj.containsKey(j)) {
            final pt = proj[j]!;
            if (!started) {
              path.moveTo(pt.dx, pt.dy);
              started = true;
            } else {
              path.lineTo(pt.dx, pt.dy);
            }
          }
        }
        if (started) {
          canvas.drawPath(path, nervePaint);
          // Pulsing neural action potential pulses
          final double pulseT = (animationValue * 4) % 1.0;
          for (int i = 0; i < jointsPath.length - 1; i++) {
            final p1 = proj[jointsPath[i]];
            final p2 = proj[jointsPath[i + 1]];
            if (p1 != null && p2 != null) {
              final pulsePos = Offset(
                p1.dx + (p2.dx - p1.dx) * pulseT,
                p1.dy + (p2.dy - p1.dy) * pulseT,
              );
              canvas.drawCircle(
                pulsePos,
                2.5,
                Paint()
                  ..color = Colors.white
                  ..style = PaintingStyle.fill,
              );
              canvas.drawCircle(
                pulsePos,
                5.0,
                Paint()
                  ..color = const Color(0xFFFFEA00).withValues(alpha: 0.35)
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.0,
              );
            }
          }
        }
      }

      // Sciatic Nerves (N. Ischiadicus - L4-S3 through glutes down posterior leg)
      drawNerveBranch([
        'spine_3',
        'spine_5',
        'pelvis',
        'hip_L',
        'knee_L',
        'achilles_L',
        'ankle_L',
      ], 'N. Ischiadicus L');
      drawNerveBranch([
        'spine_3',
        'spine_5',
        'pelvis',
        'hip_R',
        'knee_R',
        'achilles_R',
        'ankle_R',
      ], 'N. Ischiadicus R');

      // Femoral Nerves (N. Femoralis - anterior quad motor drive)
      drawNerveBranch([
        'spine_4',
        'hip_L',
        'rectus_fem_L',
        'vmo_L',
        'patella_L',
      ], 'N. Femoralis L');
      drawNerveBranch([
        'spine_4',
        'hip_R',
        'rectus_fem_R',
        'vmo_R',
        'patella_R',
      ], 'N. Femoralis R');

      // Brachial Plexus (Plexus Brachialis - cervical spine down arms)
      drawNerveBranch([
        'neck',
        'clav_L',
        'should_L',
        'elbow_L',
        'wrist_L',
      ], 'Plexus Brachialis L');
      drawNerveBranch([
        'neck',
        'clav_R',
        'should_R',
        'elbow_R',
        'wrist_R',
      ], 'Plexus Brachialis R');
    }

    // ── 11. DRAW ARTERIAL CARDIOVASCULAR CIRCULATION ──────────────────────────
    if (showVascular) {
      final arteryPaint = Paint()
        ..color = const Color(0xFFFF1744).withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;

      void drawArteryBranch(List<String> jointsPath) {
        final path = Path();
        bool started = false;
        for (final j in jointsPath) {
          if (proj.containsKey(j)) {
            final pt = proj[j]!;
            if (!started) {
              path.moveTo(pt.dx, pt.dy);
              started = true;
            } else {
              path.lineTo(pt.dx, pt.dy);
            }
          }
        }
        if (started) {
          canvas.drawPath(path, arteryPaint);
          // Blood flow erythrocytes
          final double bloodT = (animationValue * 2.5) % 1.0;
          for (int i = 0; i < jointsPath.length - 1; i++) {
            final p1 = proj[jointsPath[i]];
            final p2 = proj[jointsPath[i + 1]];
            if (p1 != null && p2 != null) {
              final bloodPos = Offset(
                p1.dx + (p2.dx - p1.dx) * bloodT,
                p1.dy + (p2.dy - p1.dy) * bloodT,
              );
              canvas.drawCircle(
                bloodPos,
                2.0,
                Paint()
                  ..color = const Color(0xFFFF5252)
                  ..style = PaintingStyle.fill,
              );
            }
          }
        }
      }

      // Aorta & Femoral / Popliteal Arteries
      drawArteryBranch([
        'sternum',
        'chest_cen',
        'spine_mid',
        'spine_low',
        'pelvis',
        'hip_L',
        'knee_L',
        'ankle_L',
      ]);
      drawArteryBranch([
        'sternum',
        'chest_cen',
        'spine_mid',
        'spine_low',
        'pelvis',
        'hip_R',
        'knee_R',
        'ankle_R',
      ]);

      // Subclavian & Brachial Arteries
      drawArteryBranch(['sternum', 'clav_L', 'should_L', 'elbow_L', 'wrist_L']);
      drawArteryBranch(['sternum', 'clav_R', 'should_R', 'elbow_R', 'wrist_R']);
    }

    // ── 12. DRAW BIOMECHANICAL FORCE VECTORS & MOMENT ARMS ────────────────────
    if (showForceVectors &&
        (selectedMuscle.isNotEmpty || activeExerciseAnimationKey != null)) {
      void drawForceVector(Offset from, Offset to, String label, Color vColor) {
        final double dx = to.dx - from.dx;
        final double dy = to.dy - from.dy;
        final double angle = math.atan2(dy, dx);
        final double len = math.sqrt(dx * dx + dy * dy);
        if (len < 1.0) return;

        final vPaint = Paint()
          ..color = vColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0;

        canvas.drawLine(from, to, vPaint);

        // Arrow head
        const double arrowSize = 6.0;
        final arrowPath = Path();
        arrowPath.moveTo(to.dx, to.dy);
        arrowPath.lineTo(
          to.dx - arrowSize * math.cos(angle - 0.5),
          to.dy - arrowSize * math.sin(angle - 0.5),
        );
        arrowPath.lineTo(
          to.dx - arrowSize * math.cos(angle + 0.5),
          to.dy - arrowSize * math.sin(angle + 0.5),
        );
        arrowPath.close();
        canvas.drawPath(
          arrowPath,
          Paint()
            ..color = vColor
            ..style = PaintingStyle.fill,
        );

        // Vector magnitude badge
        final textP = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: Colors.white,
              fontSize: 7.0,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
              shadows: [Shadow(color: vColor, blurRadius: 4)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final midPt = Offset(
          (from.dx + to.dx) * 0.5 + 8,
          (from.dy + to.dy) * 0.5 - 6,
        );
        final badgeRect = Rect.fromLTWH(
          midPt.dx - 2,
          midPt.dy - 1,
          textP.width + 4,
          textP.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badgeRect, const Radius.circular(3)),
          Paint()
            ..color = Colors.black87
            ..style = PaintingStyle.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badgeRect, const Radius.circular(3)),
          Paint()
            ..color = vColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        textP.paint(canvas, midPt);
      }

      // Draw vectors for current active muscle
      if (selectedMuscle == 'quadriceps' &&
          proj.containsKey('hip_L') &&
          proj.containsKey('patella_L')) {
        drawForceVector(
          proj['hip_L']!,
          proj['patella_L']!,
          'F_QUAD: 920 N',
          const Color(0xFFFF9500),
        );
      } else if (selectedMuscle == 'calves' &&
          proj.containsKey('knee_L') &&
          proj.containsKey('ankle_L')) {
        drawForceVector(
          proj['knee_L']!,
          proj['ankle_L']!,
          'F_ACHILLES: 2400 N',
          const Color(0xFFFF8C00),
        );
      } else if (selectedMuscle == 'glutes' &&
          proj.containsKey('pelvis') &&
          proj.containsKey('hip_L')) {
        drawForceVector(
          proj['pelvis']!,
          proj['hip_L']!,
          'F_GLUTE: 1450 N',
          const Color(0xFFFF2A85),
        );
      } else if (selectedMuscle == 'hamstrings' &&
          proj.containsKey('hip_L') &&
          proj.containsKey('knee_L')) {
        drawForceVector(
          proj['hip_L']!,
          proj['knee_L']!,
          'F_HAM: 1100 N',
          const Color(0xFFFF3B30),
        );
      } else if (selectedMuscle == 'chest' &&
          proj.containsKey('should_L') &&
          proj.containsKey('chest_cen')) {
        drawForceVector(
          proj['should_L']!,
          proj['chest_cen']!,
          'F_PECT: 780 N',
          const Color(0xFF5AC8FA),
        );
      } else if (selectedMuscle == 'back' &&
          proj.containsKey('should_L') &&
          proj.containsKey('spine_3')) {
        drawForceVector(
          proj['should_L']!,
          proj['spine_3']!,
          'F_LAT: 880 N',
          const Color(0xFFBD00FF),
        );
      }
    }

    // ── 13. DRAW 3D TOMOGRAPHIC CT/MRI CROSS-SECTION CUTTING PLANE ───────────
    if (showCrossSectionSlice) {
      final double y1 = slicePlaneHeight;
      final double y2 = y1 * math.cos(rotationAngleX);
      final double z2 = y1 * math.sin(rotationAngleX);
      final double perspectiveFactor = cameraD / (cameraD + z2);
      final Offset discCenter = Offset(
        center.dx,
        center.dy - y2 * scale * perspectiveFactor,
      );

      final double radX = scale * 0.85 * perspectiveFactor;
      final double radY =
          (scale * 0.28 * math.cos(rotationAngleX).abs() + 6.0) *
          perspectiveFactor;

      final sliceRect = Rect.fromCenter(
        center: discCenter,
        width: radX * 2,
        height: radY * 2,
      );

      // Holographic laser slice disc fill
      final laserPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF5AC8FA).withValues(alpha: 0.28),
            const Color(0xFF5AC8FA).withValues(alpha: 0.08),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
        ).createShader(sliceRect)
        ..style = PaintingStyle.fill;
      canvas.drawOval(sliceRect, laserPaint);

      // Pulsing laser boundary ring
      final ringPaint = Paint()
        ..color = const Color(
          0xFF5AC8FA,
        ).withValues(alpha: 0.85 + 0.15 * math.sin(animationValue * 15))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawOval(sliceRect, ringPaint);

      // Laser scan sweep line across slice plane
      final double sweepX =
          discCenter.dx - radX + (radX * 2 * ((animationValue * 2) % 1.0));
      canvas.drawLine(
        Offset(sweepX, discCenter.dy - radY * 0.6),
        Offset(sweepX, discCenter.dy + radY * 0.6),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      // Floating CT level indicator badge
      final ctBadge = TextPainter(
        text: TextSpan(
          text: '🔬 CT ŘEZ: ${(slicePlaneHeight * 100).toStringAsFixed(0)} cm',
          style: const TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 7.5,
            fontWeight: FontWeight.w900,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final badgePos = Offset(
        discCenter.dx + radX + 6,
        discCenter.dy - ctBadge.height * 0.5,
      );
      final badgeBox = Rect.fromLTWH(
        badgePos.dx - 3,
        badgePos.dy - 2,
        ctBadge.width + 6,
        ctBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeBox, const Radius.circular(4)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeBox, const Radius.circular(4)),
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      ctBadge.paint(canvas, badgePos);
    }

    // ── 14. DRAW CO-CONTRACTION FUNCTIONAL CHAINS & MOTOR RECRUITMENT AURAS ───
    if (showCoContractionChains) {
      void drawCoContractionAura(
        String jointName,
        String tag,
        Color auraColor,
      ) {
        if (proj.containsKey(jointName)) {
          final pt = proj[jointName]!;
          final double pulse = math.sin(animationValue * 10).abs();

          // Outer aura
          canvas.drawCircle(
            pt,
            9.0 + pulse * 4.0,
            Paint()
              ..color = auraColor.withValues(alpha: 0.25)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.0,
          );
          canvas.drawCircle(
            pt,
            3.5,
            Paint()
              ..color = auraColor
              ..style = PaintingStyle.fill,
          );

          // Small tag badge
          final tagPainter = TextPainter(
            text: TextSpan(
              text: tag,
              style: TextStyle(
                color: auraColor,
                fontSize: 6.0,
                fontWeight: FontWeight.w900,
                fontFamily: 'monospace',
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();

          final tagPos = Offset(pt.dx + 7, pt.dy - 4);
          tagPainter.paint(canvas, tagPos);
        }
      }

      if (selectedMuscle == 'quadriceps') {
        drawCoContractionAura(
          'patella_L',
          '[AG]',
          const Color(0xFFFFD700),
        ); // Agonist
        drawCoContractionAura(
          'knee_L',
          '[ANT]',
          const Color(0xFFFF2A85),
        ); // Antagonist
        drawCoContractionAura(
          'hip_L',
          '[SYN]',
          const Color(0xFF5AC8FA),
        ); // Synergist
        drawCoContractionAura(
          'pelvis',
          '[FIX]',
          const Color(0xFFBD00FF),
        ); // Fixator
      } else if (selectedMuscle == 'hamstrings') {
        drawCoContractionAura('knee_L', '[AG]', const Color(0xFFFFD700));
        drawCoContractionAura('patella_L', '[ANT]', const Color(0xFFFF2A85));
        drawCoContractionAura('hip_L', '[SYN]', const Color(0xFF5AC8FA));
        drawCoContractionAura('spine_5', '[FIX]', const Color(0xFFBD00FF));
      } else if (selectedMuscle == 'calves') {
        drawCoContractionAura('ankle_L', '[AG]', const Color(0xFFFFD700));
        drawCoContractionAura('toe_L', '[ANT]', const Color(0xFFFF2A85));
        drawCoContractionAura('knee_L', '[SYN]', const Color(0xFF5AC8FA));
      }
    }

    // ── 15. DRAW MYOFASCIAL TRIGGER POINTS & REFERRED PAIN AURAS ──────────────
    if (showTriggerPoints) {
      void drawTriggerPoint(Offset pt, String label, Color trpColor) {
        final double pulse = 0.5 + 0.5 * math.sin(animationValue * 12);

        // Radiating referred pain aura rings
        canvas.drawCircle(
          pt,
          16.0 + pulse * 8.0,
          Paint()
            ..color = trpColor.withValues(alpha: 0.15)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        canvas.drawCircle(
          pt,
          8.0,
          Paint()
            ..color = trpColor.withValues(alpha: 0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );
        canvas.drawCircle(
          pt,
          3.5,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.fill,
        );

        // Crosshair target ticks
        canvas.drawLine(
          Offset(pt.dx - 12, pt.dy),
          Offset(pt.dx + 12, pt.dy),
          Paint()
            ..color = trpColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
        canvas.drawLine(
          Offset(pt.dx, pt.dy - 12),
          Offset(pt.dx, pt.dy + 12),
          Paint()
            ..color = trpColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );

        final labelPainter = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: trpColor,
              fontSize: 6.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final bgRect = Rect.fromLTWH(
          pt.dx + 10,
          pt.dy - 6,
          labelPainter.width + 4,
          labelPainter.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = Colors.black87
            ..style = PaintingStyle.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = trpColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6,
        );
        labelPainter.paint(canvas, Offset(pt.dx + 12, pt.dy - 5));
      }

      if (selectedMuscle == 'quadriceps' && proj.containsKey('patella_L')) {
        drawTriggerPoint(
          proj['patella_L']!,
          'TrP1 (VMO)',
          const Color(0xFFFF2A85),
        );
      } else if (selectedMuscle == 'calves' && proj.containsKey('knee_L')) {
        drawTriggerPoint(
          proj['knee_L']!,
          'TrP1 (Gastrocnemius)',
          const Color(0xFFFF2A85),
        );
      } else if (selectedMuscle == 'glutes' && proj.containsKey('pelvis')) {
        drawTriggerPoint(
          proj['pelvis']!,
          'TrP1 (Piriformis)',
          const Color(0xFFFF2A85),
        );
      } else if (selectedMuscle == 'chest' && proj.containsKey('chest_L')) {
        drawTriggerPoint(
          proj['chest_L']!,
          'TrP1 (Pectoralis)',
          const Color(0xFFFF2A85),
        );
      } else if (selectedMuscle == 'back' && proj.containsKey('should_L')) {
        drawTriggerPoint(
          proj['should_L']!,
          'TrP1 (Trapezius)',
          const Color(0xFFFF2A85),
        );
      }
    }

    // ── 16. DRAW THOMAS MYERS' ANATOMY TRAINS (FASCIAL MERIDIANS) ────────────
    if (selectedFascialSling != null) {
      List<String> slingJoints = [];
      Color slingColor = const Color(0xFF5AC8FA);

      if (selectedFascialSling == 'SBL') {
        slingJoints = [
          'toe_L',
          'ankle_L',
          'knee_L',
          'hip_L',
          'pelvis',
          'spine_mid',
          'neck',
          'head',
        ];
        slingColor = const Color(0xFF5AC8FA);
      } else if (selectedFascialSling == 'SFL') {
        slingJoints = [
          'toe_L',
          'ankle_L',
          'patella_L',
          'hip_L',
          'pelvis',
          'chest_cen',
          'sternum',
          'neck',
        ];
        slingColor = const Color(0xFFFFD700);
      } else if (selectedFascialSling == 'LL') {
        slingJoints = [
          'ankle_L',
          'knee_L',
          'hip_L',
          'chest_L',
          'should_L',
          'neck',
        ];
        slingColor = const Color(0xFFFF2A85);
      } else if (selectedFascialSling == 'SPL') {
        slingJoints = [
          'neck',
          'should_R',
          'chest_cen',
          'hip_L',
          'knee_L',
          'ankle_L',
        ];
        slingColor = const Color(0xFFBD00FF);
      }

      final slingPath = Path();
      bool started = false;
      for (final j in slingJoints) {
        if (proj.containsKey(j)) {
          final pt = proj[j]!;
          if (!started) {
            slingPath.moveTo(pt.dx, pt.dy);
            started = true;
          } else {
            slingPath.lineTo(pt.dx, pt.dy);
          }
        }
      }

      if (started) {
        // Glowing wide fascial ribbon
        canvas.drawPath(
          slingPath,
          Paint()
            ..color = slingColor.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6.0
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        // Bright core laser line
        canvas.drawPath(
          slingPath,
          Paint()
            ..color = slingColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // ── 17. DRAW 3D RANGE OF MOTION (ROM) GONIOMETRIC ENVELOPE ARCS ──────────
    if (showRomArcs) {
      void drawRomArc(
        Offset centerPt,
        double radius,
        double startAngle,
        double sweepAngle,
        String label,
        Color color,
      ) {
        final arcRect = Rect.fromCircle(center: centerPt, radius: radius);

        // Sector fill
        canvas.drawArc(
          arcRect,
          startAngle,
          sweepAngle,
          true,
          Paint()
            ..color = color.withValues(alpha: 0.12)
            ..style = PaintingStyle.fill,
        );
        // Border arc
        canvas.drawArc(
          arcRect,
          startAngle,
          sweepAngle,
          false,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2,
        );

        final labelPainter = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: color,
              fontSize: 6.0,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final labelPos = Offset(centerPt.dx + radius + 4, centerPt.dy - 4);
        labelPainter.paint(canvas, labelPos);
      }

      if (proj.containsKey('knee_L')) {
        drawRomArc(
          proj['knee_L']!,
          22.0,
          0.0,
          math.pi * 0.75,
          'KOLENO ROM: 0°-140°',
          const Color(0xFF5AC8FA),
        );
      }
      if (proj.containsKey('hip_L')) {
        drawRomArc(
          proj['hip_L']!,
          26.0,
          -math.pi * 0.3,
          math.pi * 0.65,
          'KYČEL ROM: -15°/125°',
          const Color(0xFFFFD700),
        );
      }
      if (proj.containsKey('should_L')) {
        drawRomArc(
          proj['should_L']!,
          24.0,
          -math.pi * 0.5,
          math.pi * 0.9,
          'RAMENO ROM: 0°-180°',
          const Color(0xFFFF2A85),
        );
      }
    }

    // ── 18. DRAW SYNOVIAL CAPSULES & CARTILAGE INTEGRITY GLOW ────────────────
    if (showCartilageSynovia) {
      void drawCartilageHalo(Offset pt, String label, double thickness) {
        final double pulse = 0.5 + 0.5 * math.sin(animationValue * 8);

        // Synovial fluid capsule halo
        canvas.drawCircle(
          pt,
          12.0 + pulse * 3.0,
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.18)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        canvas.drawCircle(
          pt,
          6.0,
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.35)
            ..style = PaintingStyle.fill,
        );

        final labelPainter = TextPainter(
          text: TextSpan(
            text: '$label\n${thickness.toStringAsFixed(1)} mm',
            style: const TextStyle(
              color: Color(0xFF5AC8FA),
              fontSize: 6.0,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              height: 1.2,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final bgRect = Rect.fromLTWH(
          pt.dx + 9,
          pt.dy - 6,
          labelPainter.width + 4,
          labelPainter.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = Colors.black87
            ..style = PaintingStyle.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = const Color(0xFF5AC8FA)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6,
        );
        labelPainter.paint(canvas, Offset(pt.dx + 11, pt.dy - 5));
      }

      if (proj.containsKey('knee_L')) {
        drawCartilageHalo(proj['knee_L']!, 'CHRUPAVKA', 3.4);
      }
      if (proj.containsKey('hip_L')) {
        drawCartilageHalo(proj['hip_L']!, 'LABRUM', 2.8);
      }
      if (proj.containsKey('should_L')) {
        drawCartilageHalo(proj['should_L']!, 'GLENOID', 2.2);
      }
    }

    // ── 19. DRAW 3D PEDOBAROGRAPHY PRESSURE HEATMAP & COP VECTOR ──────────────
    if (showPedobarography &&
        proj.containsKey('ankle_L') &&
        proj.containsKey('toe_L')) {
      final heelPt = proj['ankle_L']!;
      final toePt = proj['toe_L']!;
      final midPt = Offset(
        (heelPt.dx + toePt.dx) * 0.5,
        (heelPt.dy + toePt.dy) * 0.5,
      );

      // Force plate ground oval
      final plateRect = Rect.fromCenter(
        center: midPt,
        width: scale * 0.45,
        height: scale * 0.16,
      );
      canvas.drawOval(
        plateRect,
        Paint()
          ..color = const Color(0xFFFF8C00).withValues(alpha: 0.15)
          ..style = PaintingStyle.fill,
      );
      canvas.drawOval(
        plateRect,
        Paint()
          ..color = const Color(0xFFFF8C00).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      // Plantar isobar pressure hotspots (Heel = Cyan, Forefoot = Gold, Big toe = Crimson)
      canvas.drawCircle(
        heelPt,
        7.0,
        Paint()
          ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.6)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        midPt,
        5.0,
        Paint()
          ..color = const Color(0xFFFFD700).withValues(alpha: 0.6)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        toePt,
        8.0,
        Paint()
          ..color = const Color(0xFFFF2A85).withValues(alpha: 0.8)
          ..style = PaintingStyle.fill,
      );

      // Ground Reaction Force (GRF) vector pointing upward
      final grfEnd = Offset(midPt.dx, midPt.dy - 35);
      canvas.drawLine(
        midPt,
        grfEnd,
        Paint()
          ..color = const Color(0xFFFFD700)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );

      // Arrowhead
      final grfArrow = Path()
        ..moveTo(grfEnd.dx, grfEnd.dy)
        ..lineTo(grfEnd.dx - 4, grfEnd.dy + 6)
        ..lineTo(grfEnd.dx + 4, grfEnd.dy + 6)
        ..close();
      canvas.drawPath(
        grfArrow,
        Paint()
          ..color = const Color(0xFFFFD700)
          ..style = PaintingStyle.fill,
      );

      final grfBadge = TextPainter(
        text: const TextSpan(
          text: 'GRF: 1.8x BW (1450 N)',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      grfBadge.paint(canvas, Offset(grfEnd.dx + 6, grfEnd.dy - 3));
    }

    // ── 20. DRAW PULMONARY VENTILATION & TRACHEOBRONCHIAL MESH ────────────────
    if (showPulmonaryMesh &&
        proj.containsKey('neck') &&
        proj.containsKey('chest_cen')) {
      final neckPt = proj['neck']!;
      final carinaPt = proj['chest_cen']!;

      // Trachea
      canvas.drawLine(
        neckPt,
        carinaPt,
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round,
      );

      // Bronchi branches
      if (proj.containsKey('chest_L') && proj.containsKey('chest_R')) {
        final leftLungPt = proj['chest_L']!;
        final rightLungPt = proj['chest_R']!;
        canvas.drawLine(
          carinaPt,
          leftLungPt,
          Paint()
            ..color = const Color(0xFF5AC8FA)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.drawLine(
          carinaPt,
          rightLungPt,
          Paint()
            ..color = const Color(0xFF5AC8FA)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );

        // Dynamic expanding lung volume lobes
        final double lungScale = 1.0 + 0.12 * math.sin(animationValue * 8);
        canvas.drawOval(
          Rect.fromCenter(
            center: leftLungPt,
            width: 26.0 * lungScale,
            height: 36.0 * lungScale,
          ),
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.18)
            ..style = PaintingStyle.fill,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: rightLungPt,
            width: 26.0 * lungScale,
            height: 36.0 * lungScale,
          ),
          Paint()
            ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.18)
            ..style = PaintingStyle.fill,
        );

        // Oxygen molecules animation
        final double oxT = (animationValue * 3.0) % 1.0;
        final oxPos = Offset(
          neckPt.dx + (carinaPt.dx - neckPt.dx) * oxT,
          neckPt.dy + (carinaPt.dy - neckPt.dy) * oxT,
        );
        canvas.drawCircle(
          oxPos,
          2.0,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.fill,
        );
      }
    }

    // ── 21. DRAW LYMPHATIC VESSEL CAPILLARY NETWORK & LYMPH NODES ────────────
    if (showLymphaticSystem) {
      void drawLymphNode(Offset pt, String label) {
        final double pulse = 0.5 + 0.5 * math.sin(animationValue * 12);
        canvas.drawCircle(
          pt,
          5.0 + pulse * 2.0,
          Paint()
            ..color = const Color(0xFF00E676).withValues(alpha: 0.3)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        canvas.drawCircle(
          pt,
          2.5,
          Paint()
            ..color = const Color(0xFF00E676)
            ..style = PaintingStyle.fill,
        );
      }

      if (proj.containsKey('neck')) drawLymphNode(proj['neck']!, 'Cervical');
      if (proj.containsKey('clav_L')) {
        drawLymphNode(proj['clav_L']!, 'Axillary');
      }
      if (proj.containsKey('clav_R')) {
        drawLymphNode(proj['clav_R']!, 'Axillary');
      }
      if (proj.containsKey('hip_L')) drawLymphNode(proj['hip_L']!, 'Inguinal');
      if (proj.containsKey('hip_R')) drawLymphNode(proj['hip_R']!, 'Inguinal');
    }

    // ── 22. DRAW 3D SPATIAL ORIENTATION COMPASS & GYROSCOPE HUD ──────────────
    final gyroCenter = Offset(size.width - 32, 32);
    final double gLen = 18.0;

    // Project 3D Gyro triad
    final double gx1 = gLen * math.cos(rotationAngle);
    final double gz1 = gLen * math.sin(rotationAngle);
    final double gy1 = -gLen * math.sin(rotationAngleX);

    // X-axis (Red)
    canvas.drawLine(
      gyroCenter,
      Offset(gyroCenter.dx + gx1, gyroCenter.dy),
      Paint()
        ..color = const Color(0xFFFF5252)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    // Y-axis (Green)
    canvas.drawLine(
      gyroCenter,
      Offset(gyroCenter.dx, gyroCenter.dy - gLen * math.cos(rotationAngleX)),
      Paint()
        ..color = const Color(0xFF69F0AE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    // Z-axis (Blue)
    canvas.drawLine(
      gyroCenter,
      Offset(gyroCenter.dx - gz1 * 0.7, gyroCenter.dy + gy1 * 0.7),
      Paint()
        ..color = const Color(0xFF448AFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Gyro backing circle
    canvas.drawCircle(
      gyroCenter,
      22.0,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.05)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // ── 23. DRAW BIOMECHANICAL KINEMATIC ERROR VECTORS ───────────────────────
    if (showKinematicErrors) {
      void drawKinematicErrorArrow(Offset start, Offset end, String warning) {
        final linePaint = Paint()
          ..color = const Color(0xFFFF1744)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4;
        canvas.drawLine(start, end, linePaint);

        final arrow = Path()
          ..moveTo(end.dx, end.dy)
          ..lineTo(end.dx - 4, end.dy - 6)
          ..lineTo(end.dx + 4, end.dy - 6)
          ..close();
        canvas.drawPath(
          arrow,
          Paint()
            ..color = const Color(0xFFFF1744)
            ..style = PaintingStyle.fill,
        );

        final badgePainter = TextPainter(
          text: TextSpan(
            text: warning,
            style: const TextStyle(
              color: Color(0xFFFF1744),
              fontSize: 6.0,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final bgRect = Rect.fromLTWH(
          end.dx - badgePainter.width * 0.5 - 2,
          end.dy + 4,
          badgePainter.width + 4,
          badgePainter.height + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = Colors.black87
            ..style = PaintingStyle.fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
          Paint()
            ..color = const Color(0xFFFF1744)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6,
        );
        badgePainter.paint(
          canvas,
          Offset(end.dx - badgePainter.width * 0.5, end.dy + 5),
        );
      }

      if (proj.containsKey('knee_L')) {
        final kneePt = proj['knee_L']!;
        drawKinematicErrorArrow(
          kneePt,
          Offset(kneePt.dx + 18, kneePt.dy),
          'VALGUS (380 N)',
        );
      }
      if (proj.containsKey('knee_R')) {
        final kneePt = proj['knee_R']!;
        drawKinematicErrorArrow(
          kneePt,
          Offset(kneePt.dx - 18, kneePt.dy),
          'VALGUS (380 N)',
        );
      }
      if (proj.containsKey('pelvis')) {
        final pelvisPt = proj['pelvis']!;
        drawKinematicErrorArrow(
          pelvisPt,
          Offset(pelvisPt.dx, pelvisPt.dy + 18),
          'L4-L5 SHEAR (145 Nm)',
        );
      }
    }

    // ── 24. DRAW CARDIAC SILHOUETTE & ECG WAVEFORM HUD ───────────────────────
    if (showCardiacHemodynamics && proj.containsKey('chest_cen')) {
      final heartPt = Offset(
        proj['chest_cen']!.dx - 6,
        proj['chest_cen']!.dy + 4,
      );
      final double heartBeat = 1.0 + 0.22 * math.sin(animationValue * 16);

      // Pulsing cardiac silhouette
      canvas.drawCircle(
        heartPt,
        14.0 * heartBeat,
        Paint()
          ..color = const Color(0xFFFF1744).withValues(alpha: 0.35)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        heartPt,
        8.0 * heartBeat,
        Paint()
          ..color = const Color(0xFFFF1744)
          ..style = PaintingStyle.fill,
      );

      // ECG Waveform HUD at bottom-left
      final ecgOrigin = Offset(24, size.height - 40);
      final ecgPath = Path()..moveTo(ecgOrigin.dx, ecgOrigin.dy);
      for (double x = 0; x < 90; x += 3) {
        final double phase = (x / 30.0 + animationValue * 4) % (math.pi * 2);
        double y = math.sin(phase) * 3.0;
        if (x > 35 && x < 55) {
          // Q-R-S complex spike
          y = -16.0 * math.sin((x - 35) / 20.0 * math.pi);
        }
        ecgPath.lineTo(ecgOrigin.dx + x, ecgOrigin.dy + y);
      }
      canvas.drawPath(
        ecgPath,
        Paint()
          ..color = const Color(0xFFFF1744)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );

      final ecgBadge = TextPainter(
        text: const TextSpan(
          text: 'EKG: 148 BPM (Q: 19.2 L/min)',
          style: TextStyle(
            color: Color(0xFFFF1744),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ecgBadge.paint(canvas, Offset(ecgOrigin.dx, ecgOrigin.dy - 22));
    }

    // ── 25. DRAW LACTATE ACIDOSIS DIFFUSION GRADIENT & PH MONITOR ─────────────
    if (showLactateAcidosis && proj.containsKey('hip_L')) {
      final legPt = proj['hip_L']!;
      final double lacPulse = 0.5 + 0.5 * math.sin(animationValue * 6);

      canvas.drawCircle(
        legPt,
        22.0 + lacPulse * 6.0,
        Paint()
          ..color = const Color(0xFFFFD700).withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );

      final lacBadge = TextPainter(
        text: const TextSpan(
          text: '[La⁻]: 6.8 mmol/L\npH: 6.82 (Acidóza)',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        legPt.dx + 12,
        legPt.dy - 8,
        lacBadge.width + 6,
        lacBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFD700)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      lacBadge.paint(canvas, Offset(legPt.dx + 15, legPt.dy - 6));
    }

    // ── 26. DRAW B-MODE & COLOR DOPPLER ULTRASOUND PROBE HUD ─────────────────
    if (showUltrasoundSonography &&
        proj.containsKey('hip_L') &&
        proj.containsKey('knee_L')) {
      final probeOrigin = Offset(
        proj['hip_L']!.dx - 12,
        (proj['hip_L']!.dy + proj['knee_L']!.dy) * 0.5,
      );

      // Probe head
      final probeRect = Rect.fromLTWH(
        probeOrigin.dx - 14,
        probeOrigin.dy - 6,
        28,
        12,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(probeRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.fill,
      );

      // Ultrasound acoustic emission cone
      final usgCone = Path()
        ..moveTo(probeOrigin.dx - 12, probeOrigin.dy + 6)
        ..lineTo(probeOrigin.dx + 12, probeOrigin.dy + 6)
        ..lineTo(probeOrigin.dx + 28, probeOrigin.dy + 38)
        ..lineTo(probeOrigin.dx - 28, probeOrigin.dy + 38)
        ..close();
      canvas.drawPath(
        usgCone,
        Paint()
          ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.14)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        usgCone,
        Paint()
          ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );

      // Fascial echogenic striation lines inside cone
      for (int i = 1; i <= 3; i++) {
        final double y = probeOrigin.dy + 8 + i * 8.0;
        final double spread = i * 6.0;
        canvas.drawLine(
          Offset(probeOrigin.dx - 10 - spread, y),
          Offset(probeOrigin.dx + 10 + spread, y),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
      }

      final usgBadge = TextPainter(
        text: const TextSpan(
          text: 'USG: 32.4 mm (θ: 14.8°)',
          style: TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      usgBadge.paint(canvas, Offset(probeOrigin.dx - 24, probeOrigin.dy + 42));
    }

    // ── 27. DRAW HENNEMAN SIZE PRINCIPLE MOTOR NEURON POOL ───────────────────
    if (showMotorUnitRecruitment && proj.containsKey('spine_5')) {
      final somaPt = proj['spine_5']!;

      // Type S (Slow, Small - Red)
      canvas.drawCircle(
        Offset(somaPt.dx - 14, somaPt.dy),
        3.5,
        Paint()
          ..color = const Color(0xFFFF5252)
          ..style = PaintingStyle.fill,
      );
      // Type FR (Intermediate, Medium - Gold)
      canvas.drawCircle(
        Offset(somaPt.dx, somaPt.dy - 12),
        5.0,
        Paint()
          ..color = const Color(0xFFFFD700)
          ..style = PaintingStyle.fill,
      );
      // Type FF (Fast-Fatigable, Large - Purple)
      canvas.drawCircle(
        Offset(somaPt.dx + 16, somaPt.dy),
        7.0,
        Paint()
          ..color = const Color(0xFFBD00FF)
          ..style = PaintingStyle.fill,
      );

      final muBadge = TextPainter(
        text: const TextSpan(
          text: 'MOTORICKÉ JEDNOTKY (42 pps)\nType S (100%) • Type FF (65%)',
          style: TextStyle(
            color: Color(0xFFBD00FF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        somaPt.dx - muBadge.width * 0.5,
        somaPt.dy + 10,
        muBadge.width + 6,
        muBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFBD00FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      muBadge.paint(
        canvas,
        Offset(somaPt.dx - muBadge.width * 0.5 + 3, somaPt.dy + 12),
      );
    }

    // ── 28. DRAW ORTHOPEDIC LIGAMENTS (ACL, PCL, MCL, LCL, ATFL) ─────────────
    if (showLigaments) {
      final ligPaint = Paint()
        ..color = const Color(0xFF00E676)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      if (proj.containsKey('knee_L')) {
        final kPt = proj['knee_L']!;
        // ACL & PCL cross
        canvas.drawLine(
          Offset(kPt.dx - 6, kPt.dy - 10),
          Offset(kPt.dx + 6, kPt.dy + 10),
          ligPaint,
        );
        canvas.drawLine(
          Offset(kPt.dx + 6, kPt.dy - 10),
          Offset(kPt.dx - 6, kPt.dy + 10),
          ligPaint,
        );
        // MCL & LCL collaterals
        canvas.drawLine(
          Offset(kPt.dx - 10, kPt.dy - 14),
          Offset(kPt.dx - 10, kPt.dy + 14),
          ligPaint,
        );
        canvas.drawLine(
          Offset(kPt.dx + 10, kPt.dy - 14),
          Offset(kPt.dx + 10, kPt.dy + 14),
          ligPaint,
        );

        final aclBadge = TextPainter(
          text: const TextSpan(
            text: 'ACL: 420 N (Stabilní)',
            style: TextStyle(
              color: Color(0xFF00E676),
              fontSize: 6.0,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        aclBadge.paint(canvas, Offset(kPt.dx + 14, kPt.dy - 4));
      }

      if (proj.containsKey('ankle_L')) {
        final aPt = proj['ankle_L']!;
        // ATFL & CFL
        canvas.drawLine(
          Offset(aPt.dx - 8, aPt.dy - 6),
          Offset(aPt.dx - 2, aPt.dy + 8),
          ligPaint,
        );
      }
    }

    // ── 29. DRAW OSMOTIC FLUID & CELLULAR HYDRATION HUD ───────────────────────
    if (showHydrationElectrolytes && proj.containsKey('hip_R')) {
      final hydPt = proj['hip_R']!;

      canvas.drawCircle(
        hydPt,
        16.0,
        Paint()
          ..color = const Color(0xFF00B0FF).withValues(alpha: 0.15)
          ..style = PaintingStyle.fill,
      );

      final hydBadge = TextPainter(
        text: const TextSpan(
          text: 'HYDRATACE: 285 mOsm/kg\nNa⁺/K⁺: OK • Křeče: 8%',
          style: TextStyle(
            color: Color(0xFF00B0FF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        hydPt.dx + 12,
        hydPt.dy - 8,
        hydBadge.width + 6,
        hydBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00B0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      hydBadge.paint(canvas, Offset(hydPt.dx + 15, hydPt.dy - 6));
    }

    // ── 30. DRAW TENDON ELASTIC STRAIN RECOIL (SEC) SPRINGS ──────────────────
    if (showTendonElasticity &&
        proj.containsKey('ankle_L') &&
        proj.containsKey('knee_L')) {
      final aPt = proj['ankle_L']!;

      // Achilles tendon spring coil
      final springPaint = Paint()
        ..color = const Color(0xFFFF6D00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final springPath = Path()..moveTo(aPt.dx + 4, aPt.dy - 24);
      for (int i = 0; i < 4; i++) {
        final double y = aPt.dy - 20 + i * 5.0;
        final double xOffset = (i % 2 == 0) ? -5.0 : 5.0;
        springPath.lineTo(aPt.dx + 4 + xOffset, y);
      }
      springPath.lineTo(aPt.dx + 4, aPt.dy);
      canvas.drawPath(springPath, springPaint);

      final tenBadge = TextPainter(
        text: const TextSpan(
          text: 'SEC: 38.5 J (k: 180 N/mm)',
          style: TextStyle(
            color: Color(0xFFFF6D00),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tenBadge.paint(canvas, Offset(aPt.dx - 48, aPt.dy - 12));
    }

    // ── 31. DRAW PROPRIOCEPTIVE REFLEX ARC (SPINDLE Ia & GOLGI Ib) ───────────
    if (showProprioceptionSpindles &&
        proj.containsKey('knee_L') &&
        proj.containsKey('hip_L')) {
      final midThigh = Offset(
        (proj['knee_L']!.dx + proj['hip_L']!.dx) * 0.5,
        (proj['knee_L']!.dy + proj['hip_L']!.dy) * 0.5,
      );

      // Spindle spiral
      canvas.drawCircle(
        midThigh,
        8.0,
        Paint()
          ..color = const Color(0xFF7C4DFF).withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        midThigh,
        4.0,
        Paint()
          ..color = const Color(0xFF7C4DFF)
          ..style = PaintingStyle.fill,
      );

      final propBadge = TextPainter(
        text: const TextSpan(
          text: 'VŘETÉNKO Ia (dL/dt: 12 cm/s)\nREFLEX: 28 ms (Monosynaptický)',
          style: TextStyle(
            color: Color(0xFF7C4DFF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midThigh.dx + 12,
        midThigh.dy - 8,
        propBadge.width + 6,
        propBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF7C4DFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      propBadge.paint(canvas, Offset(midThigh.dx + 15, midThigh.dy - 6));
    }

    // ── 32. DRAW INTRAMUSCULAR GLYCOGEN & ATP/PCr ENERGY HUD ─────────────────
    if (showGlycogenEnergy && proj.containsKey('hip_L')) {
      final glyPt = proj['hip_L']!;

      canvas.drawCircle(
        glyPt,
        18.0,
        Paint()
          ..color = const Color(0xFFFFAB00).withValues(alpha: 0.18)
          ..style = PaintingStyle.fill,
      );

      final glyBadge = TextPainter(
        text: const TextSpan(
          text: 'GLYKOGEN: 380 mmol/kg (72%)\nPCr: 68 • ATP: 24 (Stabilní)',
          style: TextStyle(
            color: Color(0xFFFFAB00),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        glyPt.dx - glyBadge.width * 0.5,
        glyPt.dy + 12,
        glyBadge.width + 6,
        glyBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFAB00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      glyBadge.paint(
        canvas,
        Offset(glyPt.dx - glyBadge.width * 0.5 + 3, glyPt.dy + 14),
      );
    }

    // ── 33. DRAW CORTICOSPINAL MOTOR TRACT (M1 DRIVE) RAY ────────────────────
    if (showCorticalDrive &&
        proj.containsKey('head') &&
        proj.containsKey('neck')) {
      final headPt = proj['head']!;
      final neckPt = proj['neck']!;

      final rayPaint = Paint()
        ..color = const Color(0xFFE040FB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4;

      canvas.drawLine(headPt, neckPt, rayPaint);
      canvas.drawCircle(
        headPt,
        6.0,
        Paint()
          ..color = const Color(0xFFE040FB).withValues(alpha: 0.35)
          ..style = PaintingStyle.fill,
      );

      final m1Badge = TextPainter(
        text: const TextSpan(
          text: 'M1 CORTEX (MEP: 3.8 mV)\nSYNCHRONIZACE: 92%',
          style: TextStyle(
            color: Color(0xFFE040FB),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        headPt.dx + 12,
        headPt.dy - 12,
        m1Badge.width + 6,
        m1Badge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFE040FB)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      m1Badge.paint(canvas, Offset(headPt.dx + 15, headPt.dy - 10));
    }

    // ── 34. DRAW MITOCHONDRIAL OXIDATIVE NETWORK ─────────────────────────────
    if (showMitochondriaOxidation &&
        proj.containsKey('knee_L') &&
        proj.containsKey('ankle_L')) {
      final kPt = proj['knee_L']!;
      final aPt = proj['ankle_L']!;
      final midCalf = Offset((kPt.dx + aPt.dx) * 0.5, (kPt.dy + aPt.dy) * 0.5);

      final mitoPaint = Paint()
        ..color = const Color(0xFF00E676).withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      for (int i = -2; i <= 2; i++) {
        canvas.drawCircle(
          Offset(midCalf.dx + i * 4, midCalf.dy + (i % 2) * 3),
          3.0,
          mitoPaint,
        );
      }

      final mitoBadge = TextPainter(
        text: const TextSpan(
          text: 'MITOCHONDRIE: 8.4%\nVO2: 62 mL/kg/min • KREBS: 12.8',
          style: TextStyle(
            color: Color(0xFF00E676),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midCalf.dx - mitoBadge.width * 0.5,
        midCalf.dy + 8,
        mitoBadge.width + 6,
        mitoBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00E676)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      mitoBadge.paint(
        canvas,
        Offset(midCalf.dx - mitoBadge.width * 0.5 + 3, midCalf.dy + 10),
      );
    }

    // ── 35. DRAW LUMBAR INTERVERTEBRAL DISC HYDROSTATIC PRESSURE ─────────────
    if (showSpineDiscPressure &&
        proj.containsKey('spine_low') &&
        proj.containsKey('pelvis')) {
      final sLow = proj['spine_low']!;
      final pel = proj['pelvis']!;
      final discPt = Offset((sLow.dx + pel.dx) * 0.5, (sLow.dy + pel.dy) * 0.5);

      final discPaint = Paint()
        ..color = const Color(0xFF00B0FF)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: discPt, width: 14, height: 4),
          const Radius.circular(2),
        ),
        discPaint,
      );

      final discBadge = TextPainter(
        text: const TextSpan(
          text: 'L4-L5 IDP: 1.42 MPa (14 bar)\nNUCLEUS: 78% H2O • ANNULUS OK',
          style: TextStyle(
            color: Color(0xFF00B0FF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        discPt.dx + 12,
        discPt.dy - 8,
        discBadge.width + 6,
        discBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00B0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      discBadge.paint(canvas, Offset(discPt.dx + 15, discPt.dy - 6));
    }

    // ── 36. DRAW INTRA-ABDOMINAL PRESSURE & HYDRAULIC CORE CYLINDER ───────────
    if (showIntraAbdominalPressure &&
        proj.containsKey('pelvis') &&
        proj.containsKey('chest_cen')) {
      final pel = proj['pelvis']!;
      final chest = proj['chest_cen']!;
      final coreCenter = Offset(
        (pel.dx + chest.dx) * 0.5,
        (pel.dy + chest.dy) * 0.5,
      );

      final cylPaint = Paint()
        ..color = const Color(0xFFFFD600).withValues(alpha: 0.15)
        ..style = PaintingStyle.fill;

      canvas.drawOval(
        Rect.fromCenter(center: coreCenter, width: 36, height: 28),
        cylPaint,
      );

      final cylStroke = Paint()
        ..color = const Color(0xFFFFD600)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawOval(
        Rect.fromCenter(center: coreCenter, width: 36, height: 28),
        cylStroke,
      );

      final iapBadge = TextPainter(
        text: const TextSpan(
          text: 'IAP: 42 mmHg (Valsalva)\nCORE: 320 N/m • -68% Smyk L4-S1',
          style: TextStyle(
            color: Color(0xFFFFD600),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        coreCenter.dx + 22,
        coreCenter.dy - 8,
        iapBadge.width + 6,
        iapBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFD600)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      iapBadge.paint(canvas, Offset(coreCenter.dx + 25, coreCenter.dy - 6));
    }

    // ── 37. DRAW MICROVASCULAR ANGIOGENESIS & CAPILLARY BED MESH ─────────────
    if (showMicrovascularAngiogenesis &&
        proj.containsKey('hip_R') &&
        proj.containsKey('knee_R')) {
      final hPt = proj['hip_R']!;
      final kPt = proj['knee_R']!;
      final midThigh = Offset((hPt.dx + kPt.dx) * 0.5, (hPt.dy + kPt.dy) * 0.5);

      final angioPaint = Paint()
        ..color = const Color(0xFFFF1744).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;

      for (int i = -3; i <= 3; i++) {
        canvas.drawLine(
          Offset(midThigh.dx + i * 3, midThigh.dy - 12),
          Offset(midThigh.dx + (i % 2 == 0 ? 4 : -4), midThigh.dy + 12),
          angioPaint,
        );
      }

      final angBadge = TextPainter(
        text: const TextSpan(
          text: 'C:F: 2.45 • 0.85 mm/s\nVEGF-A: +48% (Hypertrofie)',
          style: TextStyle(
            color: Color(0xFFFF1744),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midThigh.dx - angBadge.width * 0.5,
        midThigh.dy + 14,
        angBadge.width + 6,
        angBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF1744)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      angBadge.paint(
        canvas,
        Offset(midThigh.dx - angBadge.width * 0.5 + 3, midThigh.dy + 16),
      );
    }

    // ── 38. DRAW NEUROMUSCULAR JUNCTION & ACh VESICLE FLUX ────────────────────
    if (showSynapticACh && proj.containsKey('elbow_L')) {
      final elb = proj['elbow_L']!;

      final synPaint = Paint()
        ..color = const Color(0xFF5AC8FA)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(elb, 4.0, synPaint);
      for (int i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(elb.dx + 6 + i * 4, elb.dy - 2),
          1.2,
          Paint()..color = const Color(0xFF5AC8FA),
        );
      }

      final synBadge = TextPainter(
        text: const TextSpan(
          text: 'NMJ EPP: 45 mV (0.48 ms)\nAChE: 25k mol/s (Vzruch)',
          style: TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        elb.dx - synBadge.width - 8,
        elb.dy - 12,
        synBadge.width + 6,
        synBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      synBadge.paint(canvas, Offset(elb.dx - synBadge.width - 5, elb.dy - 10));
    }

    // ── 39. DRAW TITIN MOLECULAR NANOSPRING & PASSIVE TENSION ────────────────
    if (showTitinPassiveElasticity &&
        proj.containsKey('knee_R') &&
        proj.containsKey('ankle_R')) {
      final kPt = proj['knee_R']!;
      final aPt = proj['ankle_R']!;
      final midCalf = Offset((kPt.dx + aPt.dx) * 0.5, (kPt.dy + aPt.dy) * 0.5);

      final titinPaint = Paint()
        ..color = const Color(0xFFFF4081)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      final titinPath = Path()..moveTo(midCalf.dx - 6, midCalf.dy - 10);
      for (int i = 0; i < 4; i++) {
        final double y = midCalf.dy - 8 + i * 5.0;
        final double xOffset = (i % 2 == 0) ? -3.0 : 3.0;
        titinPath.lineTo(midCalf.dx - 6 + xOffset, y);
      }
      canvas.drawPath(titinPath, titinPaint);

      final titBadge = TextPainter(
        text: const TextSpan(
          text: 'TITIN: 85 N (L > L0)\nk: 4.8 pN/nm • Ig PEVK',
          style: TextStyle(
            color: Color(0xFFFF4081),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midCalf.dx + 8,
        midCalf.dy - 6,
        titBadge.width + 6,
        titBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF4081)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      titBadge.paint(canvas, Offset(midCalf.dx + 11, midCalf.dy - 4));
    }

    // ── 40. DRAW INTERSTITIAL FLUID COMPARTMENT & DRAINAGE ───────────────────
    if (showInterstitialFluid &&
        proj.containsKey('shoulder_L') &&
        proj.containsKey('elbow_L')) {
      final sPt = proj['shoulder_L']!;
      final ePt = proj['elbow_L']!;
      final midArm = Offset((sPt.dx + ePt.dx) * 0.5, (sPt.dy + ePt.dy) * 0.5);

      final fluidPaint = Paint()
        ..color = const Color(0xFF00B0FF).withValues(alpha: 0.20)
        ..style = PaintingStyle.fill;

      canvas.drawOval(
        Rect.fromCenter(center: midArm, width: 22, height: 36),
        fluidPaint,
      );

      final fluidStroke = Paint()
        ..color = const Color(0xFF00B0FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      canvas.drawOval(
        Rect.fromCenter(center: midArm, width: 22, height: 36),
        fluidStroke,
      );

      final ifBadge = TextPainter(
        text: const TextSpan(
          text: 'P_if: -1.2 mmHg • π_if: 14.5\nDrenáž: 2.8 μL/min/g',
          style: TextStyle(
            color: Color(0xFF00B0FF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midArm.dx - ifBadge.width - 8,
        midArm.dy - 6,
        ifBadge.width + 6,
        ifBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00B0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      ifBadge.paint(
        canvas,
        Offset(midArm.dx - ifBadge.width - 5, midArm.dy - 4),
      );
    }

    // ── 41. DRAW TRABECULAR BONE MESH & WOLFF'S REMODELING ───────────────────
    if (showTrabecularBoneRemodeling &&
        proj.containsKey('hip_L') &&
        proj.containsKey('knee_L')) {
      final hPt = proj['hip_L']!;
      final kPt = proj['knee_L']!;
      final midFemur = Offset((hPt.dx + kPt.dx) * 0.5, (hPt.dy + kPt.dy) * 0.5);

      final trabPaint = Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9;

      for (int i = -3; i <= 3; i++) {
        canvas.drawLine(
          Offset(midFemur.dx + i * 2.5, midFemur.dy - 16),
          Offset(midFemur.dx - i * 2.5, midFemur.dy + 16),
          trabPaint,
        );
      }

      final boneBadge = TextPainter(
        text: const TextSpan(
          text: 'BMD: +1.8 T • -18 mV (Piezo)\nWolff: +32% Osteogeneze',
          style: TextStyle(
            color: Color(0xFFFFD54F),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midFemur.dx - boneBadge.width * 0.5,
        midFemur.dy + 18,
        boneBadge.width + 6,
        boneBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFD54F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      boneBadge.paint(
        canvas,
        Offset(midFemur.dx - boneBadge.width * 0.5 + 3, midFemur.dy + 20),
      );
    }

    // ── 42. DRAW SARCOPLASMIC RETICULUM Ca2+ SPARKS & SERCA REUPTAKE ──────────
    if (showCalciumRyR1SERCA &&
        proj.containsKey('hip_R') &&
        proj.containsKey('knee_R')) {
      final hPt = proj['hip_R']!;
      final kPt = proj['knee_R']!;
      final midQuad = Offset(
        (hPt.dx + kPt.dx) * 0.5 + 4,
        (hPt.dy + kPt.dy) * 0.5,
      );

      final sparkPaint = Paint()
        ..color = const Color(0xFFFF9100)
        ..style = PaintingStyle.fill;

      for (int i = 0; i < 4; i++) {
        canvas.drawCircle(
          Offset(midQuad.dx + (i % 2 == 0 ? -4 : 4), midQuad.dy - 6 + i * 4),
          1.5,
          sparkPaint,
        );
      }

      final caBadge = TextPainter(
        text: const TextSpan(
          text: 'Ca2+: 1.8 μM • SERCA: 38 μmol\nTroponin-C: 94% Saturace',
          style: TextStyle(
            color: Color(0xFFFF9100),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midQuad.dx + 10,
        midQuad.dy - 6,
        caBadge.width + 6,
        caBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF9100)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      caBadge.paint(canvas, Offset(midQuad.dx + 13, midQuad.dy - 4));
    }

    // ── 43. DRAW SATELLITE STEM CELL NICHE & mTORC1 SIGNALING ─────────────────
    if (showSatelliteCellsmTOR &&
        proj.containsKey('shoulder_R') &&
        proj.containsKey('elbow_R')) {
      final sPt = proj['shoulder_R']!;
      final ePt = proj['elbow_R']!;
      final midBicep = Offset((sPt.dx + ePt.dx) * 0.5, (sPt.dy + ePt.dy) * 0.5);

      final paxPaint = Paint()
        ..color = const Color(0xFF76FF03)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(midBicep.dx + 4, midBicep.dy - 4),
        2.5,
        paxPaint,
      );
      canvas.drawCircle(
        Offset(midBicep.dx - 4, midBicep.dy + 4),
        2.0,
        paxPaint,
      );

      final mtorBadge = TextPainter(
        text: const TextSpan(
          text: 'Pax7+: +76% • 2200 μm³\nmTORC1: +82% Translace',
          style: TextStyle(
            color: Color(0xFF76FF03),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midBicep.dx + 12,
        midBicep.dy - 6,
        mtorBadge.width + 6,
        mtorBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF76FF03)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      mtorBadge.paint(canvas, Offset(midBicep.dx + 15, midBicep.dy - 4));
    }

    // ── 44. DRAW CEREBROSPINAL FLUID (CSF) & CRANIOSACRAL WAVE ────────────────
    if (showCerebrospinalFluid &&
        proj.containsKey('neck') &&
        proj.containsKey('spine_low')) {
      final nPt = proj['neck']!;
      final sPt = proj['spine_low']!;

      final csfPaint = Paint()
        ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;

      canvas.drawLine(nPt, sPt, csfPaint);

      final csfBadge = TextPainter(
        text: const TextSpan(
          text:
              'CSF: 0.35 mL/min • ICP: 9.5 mmHg\nKraniosakrální: 10 cyklů/min',
          style: TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final midSpine = Offset((nPt.dx + sPt.dx) * 0.5, (nPt.dy + sPt.dy) * 0.5);
      final bgRect = Rect.fromLTWH(
        midSpine.dx - csfBadge.width - 10,
        midSpine.dy - 6,
        csfBadge.width + 6,
        csfBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      csfBadge.paint(
        canvas,
        Offset(midSpine.dx - csfBadge.width - 7, midSpine.dy - 4),
      );
    }

    // ── 45. DRAW FASCIAL HYALURONAN & LUBRICATION GLIDE PLANE ────────────────
    if (showFascialHyaluronan &&
        proj.containsKey('hip_L') &&
        proj.containsKey('knee_L')) {
      final hPt = proj['hip_L']!;
      final kPt = proj['knee_L']!;
      final midFascia = Offset(
        (hPt.dx + kPt.dx) * 0.5 - 6,
        (hPt.dy + kPt.dy) * 0.5,
      );

      final hyalPaint = Paint()
        ..color = const Color(0xFFFF4081).withValues(alpha: 0.30)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: midFascia, width: 14, height: 32),
          const Radius.circular(4),
        ),
        hyalPaint,
      );

      final hyalBadge = TextPainter(
        text: const TextSpan(
          text:
              'HYALURONAN: 42 μg/g • η: 0.12 Pa·s\nKluzný posun: 4.2 mm (Epimysium)',
          style: TextStyle(
            color: Color(0xFFFF4081),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midFascia.dx - hyalBadge.width - 8,
        midFascia.dy + 8,
        hyalBadge.width + 6,
        hyalBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF4081)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      hyalBadge.paint(
        canvas,
        Offset(midFascia.dx - hyalBadge.width - 5, midFascia.dy + 10),
      );
    }

    // ── 46. DRAW EPIGENETIC HISTONE ACETYLATION & CHROMATIN REMODELING ────────
    if (showEpigeneticsHistones && proj.containsKey('chest_center')) {
      final cPt = proj['chest_center']!;

      final epiPaint = Paint()
        ..color = const Color(0xFFE040FB).withValues(alpha: 0.35)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(cPt.dx - 8, cPt.dy - 6), 3.5, epiPaint);
      canvas.drawCircle(Offset(cPt.dx - 4, cPt.dy + 4), 2.5, epiPaint);

      final epiBadge = TextPainter(
        text: const TextSpan(
          text: 'H3K9/27ac: +88% • PGC-1α: -42% 5mC\nrDNA Biogeneze: +120%',
          style: TextStyle(
            color: Color(0xFFE040FB),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        cPt.dx + 8,
        cPt.dy - 6,
        epiBadge.width + 6,
        epiBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFE040FB)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      epiBadge.paint(canvas, Offset(cPt.dx + 11, cPt.dy - 4));
    }

    // ── 47. DRAW PERINEURONAL NETS (PNNs) & MOTOR SYNAPTIC CONSOLIDATION ─────
    if (showPerineuronalNets && proj.containsKey('spine_mid')) {
      final sPt = proj['spine_mid']!;

      final pnnPaint = Paint()
        ..color = const Color(0xFF64FFDA).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;

      for (int i = 0; i < 3; i++) {
        canvas.drawCircle(
          Offset(sPt.dx + 6, sPt.dy - 4 + i * 4),
          2.2,
          pnnPaint,
        );
      }

      final pnnBadge = TextPainter(
        text: const TextSpan(
          text: 'PNN: +64% MMP-9 • Spiny: 1.85/μm\nBDNF: +92% Konsolidace',
          style: TextStyle(
            color: Color(0xFF64FFDA),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        sPt.dx + 14,
        sPt.dy - 6,
        pnnBadge.width + 6,
        pnnBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF64FFDA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      pnnBadge.paint(canvas, Offset(sPt.dx + 17, sPt.dy - 4));
    }

    // ── 48. DRAW DERMATOME & MYOTOME HOLOGRAPHIC BANDS ────────────────────────
    if (showDermatomesMyotomes &&
        proj.containsKey('knee_L') &&
        proj.containsKey('ankle_L')) {
      final kPt = proj['knee_L']!;
      final aPt = proj['ankle_L']!;
      final midCalf = Offset((kPt.dx + aPt.dx) * 0.5, (kPt.dy + aPt.dy) * 0.5);

      final dermPaint = Paint()
        ..color = const Color(0xFFFF9100).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5;

      canvas.drawLine(
        Offset(midCalf.dx - 8, midCalf.dy - 12),
        Offset(midCalf.dx + 8, midCalf.dy + 12),
        dermPaint,
      );

      final dermBadge = TextPainter(
        text: const TextSpan(
          text:
              'MYOTOM L5: EHL / Tibialis ant.\nDERMATOM: Lat. lýtko • 31 ms reflex',
          style: TextStyle(
            color: Color(0xFFFF9100),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midCalf.dx - dermBadge.width - 10,
        midCalf.dy - 6,
        dermBadge.width + 6,
        dermBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF9100)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      dermBadge.paint(
        canvas,
        Offset(midCalf.dx - dermBadge.width - 7, midCalf.dy - 4),
      );
    }

    // ── 49. DRAW SmO2 MUSCLE OXYMETRY & NIRS TISSUE SATURATION ───────────────
    if (showSmO2Nirs &&
        proj.containsKey('hip_R') &&
        proj.containsKey('knee_R')) {
      final hPt = proj['hip_R']!;
      final kPt = proj['knee_R']!;
      final midQuad = Offset(
        (hPt.dx + kPt.dx) * 0.5 + 4,
        (hPt.dy + kPt.dy) * 0.5,
      );

      final nirsPaint = Paint()
        ..color = const Color(0xFFFF1744).withValues(alpha: 0.32)
        ..style = PaintingStyle.fill;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: midQuad, width: 18, height: 36),
          const Radius.circular(4),
        ),
        nirsPaint,
      );

      final nirsBadge = TextPainter(
        text: const TextSpan(
          text: 'SmO2: 64% • tHb: 11.8 μM\nDeoxygenace: -1.4 %/s (NIRS)',
          style: TextStyle(
            color: Color(0xFFFF1744),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midQuad.dx + 12,
        midQuad.dy - 6,
        nirsBadge.width + 6,
        nirsBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF1744)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      nirsBadge.paint(canvas, Offset(midQuad.dx + 15, midQuad.dy - 4));
    }

    // ── 50. DRAW 3D BIOMECHANICAL CENTER OF MASS (CoM) & PLUMB LINE ───────────
    if (showCenterOfMass && proj.containsKey('pelvis')) {
      final pPt = proj['pelvis']!;

      final comPaint = Paint()
        ..color = const Color(0xFFFFD600)
        ..style = PaintingStyle.fill;

      final plumbPaint = Paint()
        ..color = const Color(0xFFFFD600).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      canvas.drawCircle(pPt, 4.5, comPaint);
      canvas.drawLine(pPt, Offset(pPt.dx, pPt.dy + 80), plumbPaint);

      final comBadge = TextPainter(
        text: const TextSpan(
          text:
              'CoM (S2): 56% Výšky • L: 14.2 kg·m²/s\nMarže stability: 4.8 cm uvnitř BoS',
          style: TextStyle(
            color: Color(0xFFFFD600),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        pPt.dx - comBadge.width * 0.5,
        pPt.dy + 12,
        comBadge.width + 6,
        comBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFD600)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      comBadge.paint(
        canvas,
        Offset(pPt.dx - comBadge.width * 0.5 + 3, pPt.dy + 14),
      );
    }

    // ── 51. DRAW ACOUSTIC MECHANOMYOGRAPHY (AMG) RIPPLE WAVES ────────────────
    if (showAcousticAMG &&
        proj.containsKey('shoulder_L') &&
        proj.containsKey('elbow_L')) {
      final sPt = proj['shoulder_L']!;
      final ePt = proj['elbow_L']!;
      final midArm = Offset((sPt.dx + ePt.dx) * 0.5, (sPt.dy + ePt.dy) * 0.5);

      final amgPaint = Paint()
        ..color = const Color(0xFF00E676).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9;

      canvas.drawCircle(midArm, 6.0, amgPaint);
      canvas.drawCircle(midArm, 12.0, amgPaint);

      final amgBadge = TextPainter(
        text: const TextSpan(
          text: 'AMG: 24 Hz • 1.42 mV RMS\nKmity můstků: 18% posun',
          style: TextStyle(
            color: Color(0xFF00E676),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midArm.dx - amgBadge.width - 10,
        midArm.dy - 6,
        amgBadge.width + 6,
        amgBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00E676)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      amgBadge.paint(
        canvas,
        Offset(midArm.dx - amgBadge.width - 7, midArm.dy - 4),
      );
    }

    // ── 52. DRAW VIRTUAL KINESIOTAPING & SUBCUTANEOUS DECOMPRESSION ──────────
    if (showKinesiotaping && proj.containsKey('knee_R')) {
      final kPt = proj['knee_R']!;

      final tapePaint = Paint()
        ..color = const Color(0xFF00B0FF).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2;

      canvas.drawLine(
        Offset(kPt.dx - 8, kPt.dy - 10),
        Offset(kPt.dx + 8, kPt.dy + 10),
        tapePaint,
      );
      canvas.drawLine(
        Offset(kPt.dx + 8, kPt.dy - 10),
        Offset(kPt.dx - 8, kPt.dy + 10),
        tapePaint,
      );

      final tapeBadge = TextPainter(
        text: const TextSpan(
          text:
              'KINESIOTAPE: 25% Recoil • ΔP: -3.5 mmHg\nAnalgezie: -45% Tlak nociceptorů',
          style: TextStyle(
            color: Color(0xFF00B0FF),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        kPt.dx + 12,
        kPt.dy - 6,
        tapeBadge.width + 6,
        tapeBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF00B0FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      tapeBadge.paint(canvas, Offset(kPt.dx + 15, kPt.dy - 4));
    }

    // ── 53. DRAW AUTOPHAGY & LYSOSOMAL MITOPHAGY (PINK1/PARKIN) ──────────────
    if (showAutophagyLysosomes &&
        proj.containsKey('hip_L') &&
        proj.containsKey('knee_L')) {
      final hPt = proj['hip_L']!;
      final kPt = proj['knee_L']!;
      final midHam = Offset(
        (hPt.dx + kPt.dx) * 0.5 - 4,
        (hPt.dy + kPt.dy) * 0.5,
      );

      final autoPaint = Paint()
        ..color = const Color(0xFF76FF03).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;

      canvas.drawCircle(Offset(midHam.dx - 4, midHam.dy - 3), 3.0, autoPaint);
      canvas.drawCircle(Offset(midHam.dx + 4, midHam.dy + 3), 2.2, autoPaint);

      final autoBadge = TextPainter(
        text: const TextSpan(
          text:
              'LC3-II: +94% • p62: -68% Clearance\nPINK1/Parkin: 88% Mitofágie',
          style: TextStyle(
            color: Color(0xFF76FF03),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midHam.dx - autoBadge.width - 10,
        midHam.dy - 6,
        autoBadge.width + 6,
        autoBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF76FF03)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      autoBadge.paint(
        canvas,
        Offset(midHam.dx - autoBadge.width - 7, midHam.dy - 4),
      );
    }

    // ── 54. DRAW EXTRACELLULAR MATRIX (ECM), INTEGRINS & TENASCIN-C ──────────
    if (showEcmIntegrins && proj.containsKey('chest_center')) {
      final cPt = proj['chest_center']!;

      final ecmPaint = Paint()
        ..color = const Color(0xFFFF4081).withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7;

      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(cPt.dx + 8, cPt.dy + 8),
          width: 10,
          height: 10,
        ),
        ecmPaint,
      );

      final ecmBadge = TextPainter(
        text: const TextSpan(
          text:
              'FAK Tyr397: +85% • Tenascin-C: +78%\nIntegrin α7β1: 92% Kotvení',
          style: TextStyle(
            color: Color(0xFFFF4081),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        cPt.dx + 16,
        cPt.dy + 4,
        ecmBadge.width + 6,
        ecmBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF4081)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      ecmBadge.paint(canvas, Offset(cPt.dx + 19, cPt.dy + 6));
    }

    // ── 55. DRAW NEUROMUSCULAR FATIGUE & SPECTRAL SHIFT (MDF / MFCV) ──────────
    if (showMdfEmgFatigue &&
        proj.containsKey('hip_R') &&
        proj.containsKey('knee_R')) {
      final hPt = proj['hip_R']!;
      final kPt = proj['knee_R']!;
      final midQuad = Offset((hPt.dx + kPt.dx) * 0.5, (hPt.dy + kPt.dy) * 0.5);

      final mdfPaint = Paint()
        ..color = const Color(0xFFFF5252).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      for (int i = 0; i < 3; i++) {
        canvas.drawLine(
          Offset(midQuad.dx - 8, midQuad.dy - 6 + i * 5),
          Offset(midQuad.dx + 8, midQuad.dy - 6 + i * 5),
          mdfPaint,
        );
      }

      final mdfBadge = TextPainter(
        text: const TextSpan(
          text:
              'MDF: 84 → 58 Hz (-31% Posun)\nMFCV: 3.1 m/s • +38% K+/H+ Únava',
          style: TextStyle(
            color: Color(0xFFFF5252),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midQuad.dx - mdfBadge.width - 10,
        midQuad.dy - 6,
        mdfBadge.width + 6,
        mdfBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF5252)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      mdfBadge.paint(
        canvas,
        Offset(midQuad.dx - mdfBadge.width - 7, midQuad.dy - 4),
      );
    }

    // ── 56. DRAW TENDON ADAPTATION & COLLAGEN CROSSLINKING (LOX) ──────────────
    if (showCollagenCrosslinkingLox && proj.containsKey('ankle_R')) {
      final aPt = proj['ankle_R']!;

      final loxPaint = Paint()
        ..color = const Color(0xFFFFAB00).withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;

      canvas.drawCircle(Offset(aPt.dx + 4, aPt.dy + 12), 3.5, loxPaint);
      canvas.drawCircle(Offset(aPt.dx - 4, aPt.dy + 18), 3.0, loxPaint);

      final loxBadge = TextPainter(
        text: const TextSpan(
          text:
              'LOX: +82% • Pyridinolin: 0.85 mol/mol\nPevnost šlachy: 95 MPa UTS',
          style: TextStyle(
            color: Color(0xFFFFAB00),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        aPt.dx + 10,
        aPt.dy + 8,
        loxBadge.width + 6,
        loxBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFFAB00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      loxBadge.paint(canvas, Offset(aPt.dx + 13, aPt.dy + 10));
    }

    // ── 57. DRAW CREATINE TRANSPORTER (SLC6A8) & OSMOPROTECTION ───────────────
    if (showCreatineTransporterSlc6a8 &&
        proj.containsKey('hip_L') &&
        proj.containsKey('knee_L')) {
      final hPt = proj['hip_L']!;
      final kPt = proj['knee_L']!;
      final midQuad = Offset(
        (hPt.dx + kPt.dx) * 0.5 - 6,
        (hPt.dy + kPt.dy) * 0.5,
      );

      final crtPaint = Paint()
        ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      canvas.drawCircle(midQuad, 4.0, crtPaint);
      canvas.drawCircle(midQuad, 7.5, crtPaint);

      final crtBadge = TextPainter(
        text: const TextSpan(
          text: 'SLC6A8: 155 mmol/kg • +64% Flux\nOsmoprotekce: +4.2% Objem',
          style: TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        midQuad.dx - crtBadge.width - 10,
        midQuad.dy - 6,
        crtBadge.width + 6,
        crtBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFF5AC8FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      crtBadge.paint(
        canvas,
        Offset(midQuad.dx - crtBadge.width - 7, midQuad.dy - 4),
      );
    }

    // ── 58. DRAW MYOENDOCRINE IRISIN (FNDC5) & ADIPOSE BROWNING ───────────────
    if (showIrisinMyokinesFndc5 && proj.containsKey('chest_center')) {
      final cPt = proj['chest_center']!;

      final iriPaint = Paint()
        ..color = const Color(0xFFFF6D00).withValues(alpha: 0.40)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(cPt.dx - 10, cPt.dy + 8), 3.0, iriPaint);
      canvas.drawCircle(Offset(cPt.dx - 4, cPt.dy + 12), 2.2, iriPaint);

      final iriBadge = TextPainter(
        text: const TextSpan(
          text:
              'IRISIN: +74% • UCP-1: +110% Browning\nGLUT4: +45% Inzulínová senzitivita',
          style: TextStyle(
            color: Color(0xFFFF6D00),
            fontSize: 6.0,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
            height: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final bgRect = Rect.fromLTWH(
        cPt.dx - iriBadge.width - 12,
        cPt.dy + 4,
        iriBadge.width + 6,
        iriBadge.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = Colors.black87
          ..style = PaintingStyle.fill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bgRect, const Radius.circular(3)),
        Paint()
          ..color = const Color(0xFFFF6D00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6,
      );
      iriBadge.paint(canvas, Offset(cPt.dx - iriBadge.width - 9, cPt.dy + 6));
    }

    // Holographic skeleton labels for medical students
    if (explodeFactor > 0.25) {
      final double labelOpacity = ((explodeFactor - 0.25) / 0.55).clamp(
        0.0,
        1.0,
      );
      final labelPaint = Paint()
        ..color = const Color(0xFF5AC8FA).withValues(alpha: labelOpacity * 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5;

      final textPainter = TextPainter(textDirection: TextDirection.ltr);

      void drawSkeletonLabel(
        String jointName,
        String czechName,
        String latinName,
        Offset labelOffset,
      ) {
        if (proj.containsKey(jointName)) {
          final Offset jointPt = proj[jointName]!;
          final Offset textPt = Offset(
            jointPt.dx + labelOffset.dx,
            jointPt.dy + labelOffset.dy,
          );

          // Draw dotted leader line
          final linePaint = Paint()
            ..color = const Color(
              0xFF5AC8FA,
            ).withValues(alpha: labelOpacity * 0.4)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8;
          canvas.drawLine(jointPt, textPt, linePaint);
          canvas.drawCircle(
            jointPt,
            2.0,
            Paint()
              ..color = const Color(0xFF5AC8FA).withValues(alpha: labelOpacity)
              ..style = PaintingStyle.fill,
          );

          // Draw small backing frame
          textPainter.text = TextSpan(
            text: '$czechName\n($latinName)',
            style: TextStyle(
              color: const Color(
                0xFF5AC8FA,
              ).withValues(alpha: labelOpacity * 0.95),
              fontSize: 6.5,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              height: 1.25,
            ),
          );
          textPainter.layout();

          // Draw a small high-tech corner tick border around text
          final double textW = textPainter.width;
          final double textH = textPainter.height;
          final Rect textRect = Rect.fromLTWH(
            textPt.dx - 4,
            textPt.dy - 3,
            textW + 8,
            textH + 6,
          );
          canvas.drawRect(
            textRect,
            Paint()
              ..color = Colors.black.withValues(alpha: labelOpacity * 0.6)
              ..style = PaintingStyle.fill,
          );
          canvas.drawRect(textRect, labelPaint);

          // Draw small corner ticks
          final tickPaint = Paint()
            ..color = const Color(
              0xFF5AC8FA,
            ).withValues(alpha: labelOpacity * 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0;
          canvas.drawLine(
            textRect.topLeft,
            Offset(textRect.left + 3, textRect.top),
            tickPaint,
          );
          canvas.drawLine(
            textRect.topLeft,
            Offset(textRect.left, textRect.top + 3),
            tickPaint,
          );
          canvas.drawLine(
            textRect.bottomRight,
            Offset(textRect.right - 3, textRect.bottom),
            tickPaint,
          );
          canvas.drawLine(
            textRect.bottomRight,
            Offset(textRect.right, textRect.bottom - 3),
            tickPaint,
          );

          textPainter.paint(canvas, textPt);
        }
      }

      // Draw various key labels depending on rotation angle to avoid overlapping!
      final double deg = (rotationAngle * 180 / math.pi) % 360;
      final bool isFront = deg < 90 || deg > 270;

      if (isFront) {
        drawSkeletonLabel('head', 'LEBKA', 'CRANIUM', const Offset(45, -18));
        drawSkeletonLabel(
          'sternum',
          'HRUDNÍ KOST',
          'STERNUM',
          const Offset(-75, -5),
        );
        drawSkeletonLabel(
          'clav_R',
          'KLÍČNÍ KOST',
          'CLAVICULA',
          const Offset(45, -15),
        );
        drawSkeletonLabel('pelvis', 'PÁNEV', 'PELVIS', const Offset(-65, 10));
        drawSkeletonLabel('knee_R', 'ČÉŠKA', 'PATELLA', const Offset(35, 15));
        drawSkeletonLabel('ankle_L', 'HLEZNO', 'TALUS', const Offset(-45, -12));
      } else {
        drawSkeletonLabel('head', 'LEBKA', 'CRANIUM', const Offset(-45, -18));
        drawSkeletonLabel(
          'spine_2',
          'HRUDNÍ PÁTEŘ',
          'VERTEBRAE T.',
          const Offset(65, -8),
        );
        drawSkeletonLabel(
          'spine_5',
          'BEDERNÍ PÁTEŘ',
          'VERTEBRAE L.',
          const Offset(-65, 8),
        );
        drawSkeletonLabel(
          'pelvis',
          'KŘÍŽOVÁ KOST',
          'OS SACRUM',
          const Offset(65, 12),
        );
        drawSkeletonLabel(
          'ankle_R',
          'PATNÍ KOST',
          'CALCANEUS',
          const Offset(45, 12),
        );
      }
    }

    // 8. Draw FRONT-SIDE HSL particles (rz >= 0) wraps in 3D
    _drawParticles(canvas, center, scale, rotationAngle, rotationAngleX, false);
  }

  // Draw HSL Orbital Particles with 2-axis rotations
  void _drawParticles(
    Canvas canvas,
    Offset center,
    double scale,
    double rotationAngle,
    double rotationAngleX,
    bool drawBackBatch,
  ) {
    const int particleCount = 42;
    final particlePaint = Paint()..style = PaintingStyle.fill;
    const double cameraD = 4.0;

    for (int i = 0; i < particleCount; i++) {
      final double angleOffset = i * (2 * math.pi / particleCount);
      final double radius =
          scale * (0.85 + 0.35 * math.sin(i * 1.7 + animationValue * 5));
      final double orbitSpeed = 0.45 + (i % 2) * 0.45;
      final double currentAngle =
          angleOffset + (animationValue * math.pi * 2 * orbitSpeed);

      // Coordinates in local space
      final double x3d = radius * math.cos(currentAngle);
      final double z3d = radius * math.sin(currentAngle) * 0.5;
      final double y3d = -scale * 0.9 + (i * scale * 2.25 / particleCount);

      // Rotate Y (Yaw)
      final double y1 = y3d;
      final double x1 =
          x3d * math.cos(rotationAngle) - z3d * math.sin(rotationAngle);
      final double z1 =
          x3d * math.sin(rotationAngle) + z3d * math.cos(rotationAngle);

      // Rotate X (Pitch)
      final double x2 = x1;
      final double y2 =
          y1 * math.cos(rotationAngleX) - z1 * math.sin(rotationAngleX);
      final double z2 =
          y1 * math.sin(rotationAngleX) + z1 * math.cos(rotationAngleX);

      // Depth check
      if (drawBackBatch && z2 >= 0) continue;
      if (!drawBackBatch && z2 < 0) continue;

      // Perspective projection
      final double perspectiveFactor = cameraD / (cameraD + z2);
      final double px = center.dx + x2 * perspectiveFactor;
      final double py = center.dy - y2 * perspectiveFactor;

      final double size = 1.2 + (math.sin(animationValue * 10 + i).abs() * 2.2);

      // Highlight particles matching active height
      double selectedHeightMin = -99.0;
      double selectedHeightMax = 99.0;
      Color highlightColor = const Color(0xFF5AC8FA);

      if (selectedMuscle == 'quadriceps') {
        selectedHeightMin = -0.4;
        selectedHeightMax = 0.1;
        highlightColor = const Color(0xFFFFD700);
      } else if (selectedMuscle == 'hamstrings') {
        selectedHeightMin = -0.4;
        selectedHeightMax = 0.1;
        highlightColor = const Color(0xFFFF2A85);
      } else if (selectedMuscle == 'glutes') {
        selectedHeightMin = 0.0;
        selectedHeightMax = 0.4;
        highlightColor = const Color(0xFFFF2A85);
      } else if (selectedMuscle == 'calves') {
        selectedHeightMin = -0.9;
        selectedHeightMax = -0.3;
        highlightColor = const Color(0xFFFFD700);
      } else if (selectedMuscle == 'core') {
        selectedHeightMin = 0.1;
        selectedHeightMax = 0.6;
        highlightColor = const Color(0xFF5AC8FA);
      } else if (selectedMuscle == 'chest') {
        selectedHeightMin = 0.6;
        selectedHeightMax = 0.9;
        highlightColor = const Color(0xFFBD00FF);
      } else if (selectedMuscle == 'back') {
        selectedHeightMin = 0.2;
        selectedHeightMax = 0.9;
        highlightColor = const Color(0xFFBD00FF);
      } else if (selectedMuscle == 'shoulders') {
        selectedHeightMin = 0.8;
        selectedHeightMax = 1.1;
        highlightColor = const Color(0xFFBD00FF);
      } else if (selectedMuscle == 'arms') {
        selectedHeightMin = 0.0;
        selectedHeightMax = 0.8;
        highlightColor = const Color(0xFF5AC8FA);
      } else if (selectedMuscle == 'neck') {
        selectedHeightMin = 0.9;
        selectedHeightMax = 1.3;
        highlightColor = const Color(0xFFBD00FF);
      }

      final double normY = y3d / scale;
      final bool isNearSelectedHeight =
          normY >= selectedHeightMin && normY <= selectedHeightMax;

      Color particleColor = Color.lerp(
        const Color(0xFF5AC8FA),
        const Color(0xFFBD00FF),
        (math.sin(i.toDouble()) + 1.0) / 2.0,
      )!;

      if (isNearSelectedHeight) {
        particleColor = highlightColor;
      }

      final double alphaScale = z2 < 0 ? 0.35 : 1.0;
      final glowPaint = Paint()
        ..color = particleColor.withValues(alpha: 0.25 * alphaScale)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
      canvas.drawCircle(Offset(px, py), size * 2.5, glowPaint);

      particlePaint.color = particleColor.withValues(alpha: 0.90 * alphaScale);
      canvas.drawCircle(Offset(px, py), size, particlePaint);
      canvas.drawCircle(
        Offset(px, py),
        size * 0.4,
        Paint()..color = Colors.white.withValues(alpha: 0.8 * alphaScale),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AnatomicalBodyPainter oldDelegate) =>
      oldDelegate.rotationAngle != rotationAngle ||
      oldDelegate.rotationAngleX != rotationAngleX ||
      oldDelegate.cameraScale != cameraScale ||
      oldDelegate.animationValue != animationValue ||
      oldDelegate.isMale != isMale ||
      oldDelegate.selectedMuscle != selectedMuscle ||
      oldDelegate.selectedSubMuscle != selectedSubMuscle ||
      oldDelegate.fatigueLevels != fatigueLevels ||
      oldDelegate.activeExerciseInfluence != activeExerciseInfluence ||
      oldDelegate.gaitPhase != gaitPhase ||
      oldDelegate.activeExerciseAnimationKey != activeExerciseAnimationKey ||
      oldDelegate.exerciseRepPhase != exerciseRepPhase;
}

class _Point3D {
  final double x;
  final double y;
  final double z;

  _Point3D(this.x, this.y, this.z);
}

class _MuscleFace {
  final String key;
  final List<String> jointNames;
  final Color baseColor;
  final double zOffset;

  _MuscleFace({
    required this.key,
    required this.jointNames,
    required this.baseColor,
    required this.zOffset,
  });
}

class _DrawableFace {
  final _MuscleFace face;
  final List<Offset> points;
  final double centroidZ;
  final double normalZ;
  final double intensity;

  _DrawableFace({
    required this.face,
    required this.points,
    required this.centroidZ,
    required this.normalZ,
    required this.intensity,
  });
}

// ── MYO-ELECTRIC EMG OSCILLOSCOPE WIDGET ──────────────────────────────────────
class EmgOscilloscope extends StatefulWidget {
  final String muscleKey;
  final double fatigue;
  final double contraction;

  const EmgOscilloscope({
    super.key,
    required this.muscleKey,
    required this.fatigue,
    required this.contraction,
  });

  @override
  State<EmgOscilloscope> createState() => _EmgOscilloscopeState();
}

class _EmgOscilloscopeState extends State<EmgOscilloscope>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return CustomPaint(
            size: const Size(double.infinity, 60),
            painter: _EmgWavePainter(
              animationValue: _controller.value,
              fatigue: widget.fatigue,
              contraction: widget.contraction,
            ),
          );
        },
      ),
    );
  }
}

class _EmgWavePainter extends CustomPainter {
  final double animationValue;
  final double fatigue;
  final double contraction;

  _EmgWavePainter({
    required this.animationValue,
    required this.fatigue,
    required this.contraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Dark cyber frame backing
    final framePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(10),
      ),
      framePaint,
    );

    final borderPaint = Paint()
      ..color = Colors.white10
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(10),
      ),
      borderPaint,
    );

    // Grid lines for oscilloscope
    final gridPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (double x = 0; x < width; x += 22) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }
    for (double y = 0; y < height; y += 14) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Generate electromyographical wave
    final path = Path();
    path.moveTo(0, height * 0.5);

    final double activeLevel = 0.12 + contraction * 0.88;
    final double fatigueScale = 1.0 + (fatigue / 100.0) * 1.5;

    for (double x = 0; x < width; x++) {
      // Base phase shifts
      final double phase =
          (x / width) * 5 * math.pi - (animationValue * 2 * math.pi);

      // Multi-frequency noise harmonics
      double noise = math.sin(phase * 14 * fatigueScale) * 1.6;
      noise += math.sin(phase * 31 * fatigueScale) * 0.7;

      // Sharp neural firing spikes
      double spike = 0.0;
      if (math.sin(phase * 5.2).abs() > 0.83) {
        spike = math.sin(phase * 92) * 13.5 * activeLevel;
      }
      if (math.cos(phase * 7.8).abs() > 0.88) {
        spike += math.cos(phase * 140) * 9.0 * activeLevel;
      }

      final double y =
          height * 0.5 + (noise * (1.0 + contraction * 2.2)) + spike;
      path.lineTo(x, y.clamp(2.0, height - 2.0));
    }

    // Glowing paths
    final wavePaint = Paint()
      ..color = const Color(0xFF5AC8FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final glowPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.8);

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, wavePaint);

    // Render signal stats in top corner
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    final int frequency = contraction > 0.5
        ? (activeLevel * 140 + math.sin(animationValue * 10) * 5).round()
        : (12 + fatigue * 0.2 + math.sin(animationValue * 15) * 2).round();

    final String status = contraction > 0.5
        ? 'EMG: MAX REKRUTACE ($frequency Hz)'
        : 'EMG: TONUS / KLID ($frequency Hz)';

    textPainter.text = TextSpan(
      text: status,
      style: const TextStyle(
        color: Color(0xFF5AC8FA),
        fontSize: 7.5,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.6,
      ),
    );
    textPainter.layout();
    textPainter.paint(canvas, const Offset(6, 4));
  }

  @override
  bool shouldRepaint(covariant _EmgWavePainter oldDelegate) =>
      oldDelegate.animationValue != animationValue ||
      oldDelegate.fatigue != fatigue ||
      oldDelegate.contraction != contraction;
}

// ── 3D CELESTIAL RPG GEMSTONE PAINTER ─────────────────────────────────────────
class _CelestialGemPainter extends CustomPainter {
  final double animationValue;
  final bool isBalanced;
  final String shapeType;
  final Color gemColor;

  _CelestialGemPainter({
    required this.animationValue,
    required this.isBalanced,
    required this.shapeType,
    required this.gemColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width * 0.5, height * 0.5);

    // Scale of the crystal
    final double scale = 13.0;

    // Define 3D vertices based on shapeType
    final List<_Point3D> vertices = [];
    final List<List<int>> faces = [];

    if (shapeType == 'tetra') {
      // Regular Tetrahedron (4 vertices, 4 faces) - Kinetický Štít (glowing green)
      vertices.addAll([
        _Point3D(0.0, 1.25, 0.0), // Top
        _Point3D(1.0, -0.6, 0.57), // Bottom right front
        _Point3D(-1.0, -0.6, 0.57), // Bottom left front
        _Point3D(0.0, -0.6, -1.15), // Bottom back
      ]);
      faces.addAll([
        [0, 1, 2], // Front
        [0, 2, 3], // Left Back
        [0, 3, 1], // Right Back
        [1, 3, 2], // Bottom base
      ]);
    } else if (shapeType == 'octa') {
      // Regular Octahedron (6 vertices, 8 faces) - Mitochondriální Rezonance (glowing cyan)
      vertices.addAll([
        _Point3D(0.0, 1.25, 0.0), // Top tip
        _Point3D(0.0, -1.25, 0.0), // Bottom tip
        _Point3D(1.0, 0.0, 1.0), // Mid 1
        _Point3D(-1.0, 0.0, 1.0), // Mid 2
        _Point3D(-1.0, 0.0, -1.0), // Mid 3
        _Point3D(1.0, 0.0, -1.0), // Mid 4
      ]);
      faces.addAll([
        [0, 2, 3], // top front
        [0, 3, 4], // top left
        [0, 4, 5], // top back
        [0, 5, 2], // top right
        [1, 3, 2], // bottom front
        [1, 4, 3], // bottom left
        [1, 5, 4], // bottom back
        [1, 2, 5], // bottom right
      ]);
    } else {
      // Regular Icosahedron (12 vertices, 20 faces) - Synergie Přetížení (glowing gold)
      final double phi = 1.6180339887 * 0.7;
      final double a = 1.0 * 0.7;
      vertices.addAll([
        _Point3D(0.0, a, phi), // 0
        _Point3D(0.0, a, -phi), // 1
        _Point3D(0.0, -a, phi), // 2
        _Point3D(0.0, -a, -phi), // 3
        _Point3D(a, phi, 0.0), // 4
        _Point3D(a, -phi, 0.0), // 5
        _Point3D(-a, phi, 0.0), // 6
        _Point3D(-a, -phi, 0.0), // 7
        _Point3D(phi, 0.0, a), // 8
        _Point3D(phi, 0.0, -a), // 9
        _Point3D(-phi, 0.0, a), // 10
        _Point3D(-phi, 0.0, -a), // 11
      ]);
      faces.addAll([
        [0, 4, 8],
        [0, 8, 2],
        [0, 2, 10],
        [0, 10, 6],
        [0, 6, 4],
        [1, 6, 11],
        [1, 11, 3],
        [1, 3, 9],
        [1, 9, 4],
        [1, 4, 6],
        [3, 5, 9],
        [3, 2, 5],
        [3, 7, 2],
        [3, 11, 7],
        [8, 4, 9],
        [8, 9, 5],
        [8, 5, 2],
        [10, 2, 7],
        [10, 7, 11],
        [10, 11, 6],
      ]);
    }

    // Dynamic rotation angles
    final double angleY = animationValue * math.pi * 2;
    final double angleX = math.sin(animationValue * math.pi * 2) * 0.28;

    // Rotate vertices in 3D
    final List<_Point3D> rotated = vertices.map((pt) {
      // Pitch (X-axis) rotation
      final double y = pt.y * math.cos(angleX) - pt.z * math.sin(angleX);
      final double z = pt.y * math.sin(angleX) + pt.z * math.cos(angleX);
      final double x = pt.x;

      // Yaw (Y-axis) rotation
      final double rx = x * math.cos(angleY) - z * math.sin(angleY);
      final double rz = x * math.sin(angleY) + z * math.cos(angleY);

      return _Point3D(rx, y, rz);
    }).toList();

    // Project points into 2D canvas space
    final List<Offset> projected = rotated.map((pt) {
      return Offset(center.dx + pt.x * scale, center.dy - pt.y * scale);
    }).toList();

    // Collect drawable crystal faces with average Z depth and normals
    final List<_DrawableFaceOcta> drawable = [];
    for (int i = 0; i < faces.length; i++) {
      final idx = faces[i];
      final v0 = rotated[idx[0]];
      final v1 = rotated[idx[1]];
      final v2 = rotated[idx[2]];

      final avgZ = (v0.z + v1.z + v2.z) / 3.0;

      // Calculate Normal
      final ex = v1.x - v0.x;
      final ey = v1.y - v0.y;
      final ez = v1.z - v0.z;

      final fx = v2.x - v0.x;
      final fy = v2.y - v0.y;
      final fz = v2.z - v0.z;

      final nx = ey * fz - ez * fy;
      final ny = ez * fx - ex * fz;
      final nz = ex * fy - ey * fx;

      final len = math.sqrt(nx * nx + ny * ny + nz * nz);
      double normalZ = 0.0;
      double intensity = 0.45;
      if (len > 0.0001) {
        normalZ = nz / len;
        // Directional light vector normalized
        final double lDot =
            (nx / len) * 0.36 + (ny / len) * 0.58 + (nz / len) * 0.73;
        intensity = 0.35 + 0.65 * lDot.clamp(0.0, 1.0);
      }

      drawable.add(
        _DrawableFaceOcta(
          points: [projected[idx[0]], projected[idx[1]], projected[idx[2]]],
          avgZ: avgZ,
          normalZ: normalZ,
          intensity: intensity,
          faceIndex: i,
        ),
      );
    }

    // Sort by depth (Painter's Algorithm)
    drawable.sort((a, b) => a.avgZ.compareTo(b.avgZ));

    final Color primaryColor = isBalanced ? gemColor : const Color(0xFF94A3B8);

    // Active crystal outer aura
    if (isBalanced) {
      final auraPaint = Paint()
        ..color = primaryColor.withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8.0);
      canvas.drawCircle(center, scale * 1.5, auraPaint);
    }

    // Draw depth-sorted faces
    for (final f in drawable) {
      final bool isFront = f.normalZ >= 0.0;

      final path = Path();
      path.moveTo(f.points[0].dx, f.points[0].dy);
      path.lineTo(f.points[1].dx, f.points[1].dy);
      path.lineTo(f.points[2].dx, f.points[2].dy);
      path.close();

      // Face gradient coloration
      final baseFaceColor = isBalanced
          ? Color.lerp(
              primaryColor,
              Colors.white,
              f.faceIndex / (faces.length * 1.25),
            )!
          : const Color(0xFF64748B);

      final double fillOpacity = isFront ? 0.65 : 0.22;
      final double strokeOpacity = isFront ? 0.85 : 0.30;

      final fillPaint = Paint()
        ..color = baseFaceColor.withValues(alpha: fillOpacity * f.intensity)
        ..style = PaintingStyle.fill;

      final strokePaint = Paint()
        ..color = baseFaceColor.withValues(alpha: strokeOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isFront ? 1.0 : 0.5;

      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);

      // Dynamic specular flare lines on top front faces
      if (isBalanced && isFront && (f.faceIndex == 0 || f.faceIndex == 3)) {
        final flarePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.4)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        canvas.drawLine(f.points[0], f.points[1], flarePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CelestialGemPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.isBalanced != isBalanced ||
        oldDelegate.shapeType != shapeType ||
        oldDelegate.gemColor != gemColor;
  }
}

class _DrawableFaceOcta {
  final List<Offset> points;
  final double avgZ;
  final double normalZ;
  final double intensity;
  final int faceIndex;

  _DrawableFaceOcta({
    required this.points,
    required this.avgZ,
    required this.normalZ,
    required this.intensity,
    required this.faceIndex,
  });
}

class _MiniBodyPainter extends CustomPainter {
  final String primaryMuscle;
  final List<String> secondaryMuscles;

  _MiniBodyPainter({
    required this.primaryMuscle,
    required this.secondaryMuscles,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final center = Offset(width * 0.5, height * 0.5);
    final double scale = 25.0;

    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(
      Offset(center.dx, center.dy - 2.5 * scale),
      0.4 * scale,
      paint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - 2.1 * scale),
      Offset(center.dx, center.dy - 0.4 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - 1.2 * scale, center.dy - 1.8 * scale),
      Offset(center.dx + 1.2 * scale, center.dy - 1.8 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - 1.2 * scale, center.dy - 1.8 * scale),
      Offset(center.dx - 1.4 * scale, center.dy - 0.6 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx + 1.2 * scale, center.dy - 1.8 * scale),
      Offset(center.dx + 1.4 * scale, center.dy - 0.6 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - 0.6 * scale, center.dy - 0.4 * scale),
      Offset(center.dx + 0.6 * scale, center.dy - 0.4 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx - 0.6 * scale, center.dy - 0.4 * scale),
      Offset(center.dx - 0.7 * scale, center.dy + 1.4 * scale),
      paint,
    );
    canvas.drawLine(
      Offset(center.dx + 0.6 * scale, center.dy - 0.4 * scale),
      Offset(center.dx + 0.7 * scale, center.dy + 1.4 * scale),
      paint,
    );

    void paintMuscleMarker(String key, Color color) {
      Offset pos = center;
      double rad = 8.0;
      if (key == 'quadriceps') {
        pos = Offset(center.dx - 0.3 * scale, center.dy + 0.3 * scale);
        rad = 10;
      } else if (key == 'hamstrings') {
        pos = Offset(center.dx + 0.3 * scale, center.dy + 0.3 * scale);
        rad = 10;
      } else if (key == 'glutes') {
        pos = Offset(center.dx, center.dy - 0.2 * scale);
        rad = 9;
      } else if (key == 'calves') {
        pos = Offset(center.dx - 0.3 * scale, center.dy + 0.9 * scale);
        rad = 8;
      } else if (key == 'core') {
        pos = Offset(center.dx, center.dy - 0.9 * scale);
        rad = 11;
      } else if (key == 'chest') {
        pos = Offset(center.dx, center.dy - 1.4 * scale);
        rad = 10;
      } else if (key == 'back') {
        pos = Offset(center.dx, center.dy - 1.4 * scale);
        rad = 10;
      } else if (key == 'shoulders') {
        pos = Offset(center.dx - 0.8 * scale, center.dy - 1.7 * scale);
        rad = 8;
      } else if (key == 'arms') {
        pos = Offset(center.dx - 1.0 * scale, center.dy - 1.2 * scale);
        rad = 8;
      } else if (key == 'neck') {
        pos = Offset(center.dx, center.dy - 2.1 * scale);
        rad = 6;
      }

      canvas.drawCircle(
        pos,
        rad,
        Paint()
          ..color = color.withValues(alpha: 0.18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
      );
      canvas.drawCircle(
        pos,
        rad,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25,
      );
      canvas.drawCircle(
        pos,
        2.0,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
    }

    for (final sec in secondaryMuscles) {
      paintMuscleMarker(sec, const Color(0xFFFF2A85)); // Secondary pink
    }
    paintMuscleMarker(primaryMuscle, const Color(0xFFFFD700)); // Primary gold
  }

  @override
  bool shouldRepaint(covariant _MiniBodyPainter oldDelegate) =>
      oldDelegate.primaryMuscle != primaryMuscle ||
      oldDelegate.secondaryMuscles != secondaryMuscles;
}

class _BiochemicalChartPainter extends CustomPainter {
  final double scrubMinutes;
  final double totalLoad;
  final double animationValue;

  _BiochemicalChartPainter({
    required this.scrubMinutes,
    required this.totalLoad,
    required this.animationValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw background panel
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.15)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(12),
      ),
      bgPaint,
    );

    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(12),
      ),
      borderPaint,
    );

    // Grid lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.02)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (double x = 0; x < width; x += width / 6) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }
    for (double y = 0; y < height; y += height / 4) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    // Helper to map (minute [0..90], value [0..100] percent) to Offset
    Offset mapPercent(double minute, double percent) {
      final double x = (minute / 90.0) * width;
      final double y = height - (percent / 100.0) * height;
      return Offset(x.clamp(0.0, width), y.clamp(0.0, height));
    }

    // Helper to map (minute [0..90], lactate mmol/L [0..12.0]) to Offset
    Offset mapLactate(double minute, double mmol) {
      final double x = (minute / 90.0) * width;
      final double y = height - (mmol / 12.0) * height;
      return Offset(x.clamp(0.0, width), y.clamp(0.0, height));
    }

    // Draw Lactate 4.0 mmol/L threshold horizontal line
    final threshPaint = Paint()
      ..color = const Color(0xFFFF2A85).withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final double threshY = height - (4.0 / 12.0) * height;
    // Dotted line
    const double dashWidth = 4.0;
    const double dashSpace = 4.0;
    double currentX = 0.0;
    while (currentX < width) {
      canvas.drawLine(
        Offset(currentX, threshY),
        Offset(currentX + dashWidth, threshY),
        threshPaint,
      );
      currentX += dashWidth + dashSpace;
    }

    // Draw Threshold text label
    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = const TextSpan(
      text: 'ANEROBNÍ PRÁH (4.0 mmol/L)',
      style: TextStyle(
        color: Color(0xFFFF2A85),
        fontSize: 6,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
      ),
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(6, threshY - 8));

    // Paths for curves
    final atpPath = Path();
    final lactatePath = Path();
    final smo2Path = Path();

    // Data lists for drawing gradient areas
    final List<Offset> atpPoints = [];
    final List<Offset> lactatePoints = [];
    final List<Offset> smo2Points = [];

    for (int m = 0; m <= 90; m++) {
      final double t = m.toDouble();

      // Calculate values based on mathematical models in state/UI
      final double atpVal =
          (100.0 -
                  (100.0 - 32.0) *
                      (1.0 - math.exp(-t * 0.015 * (1.0 + totalLoad / 40.0))))
              .clamp(32.0, 100.0);
      final double lacVal =
          1.1 + (totalLoad * 0.12) * (1.0 - math.exp(-t * 0.045));
      final double smo2Val =
          (94.0 -
                  (totalLoad * 0.52) * (1.0 - math.exp(-t * 0.03)) +
                  4.5 * math.sin(t * 0.35 + animationValue * 4.0))
              .clamp(38.0, 95.0);

      final pAtp = mapPercent(t, atpVal);
      final pLac = mapLactate(t, lacVal);
      final pSmo2 = mapPercent(t, smo2Val);

      atpPoints.add(pAtp);
      lactatePoints.add(pLac);
      smo2Points.add(pSmo2);

      if (m == 0) {
        atpPath.moveTo(pAtp.dx, pAtp.dy);
        lactatePath.moveTo(pLac.dx, pLac.dy);
        smo2Path.moveTo(pSmo2.dx, pSmo2.dy);
      } else {
        atpPath.lineTo(pAtp.dx, pAtp.dy);
        lactatePath.lineTo(pLac.dx, pLac.dy);
        smo2Path.lineTo(pSmo2.dx, pSmo2.dy);
      }
    }

    // Draw shaded area under ATP (Greenish glow)
    final atpAreaPath = Path.from(atpPath)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    final atpGlowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF39FF14).withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawPath(atpAreaPath, atpGlowPaint);

    // Draw shaded area under SmO2 (Cyan glow)
    final smo2AreaPath = Path.from(smo2Path)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    final smo2GlowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF5AC8FA).withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawPath(smo2AreaPath, smo2GlowPaint);

    // Draw shaded area under Lactate (Pink glow)
    final lactateAreaPath = Path.from(lactatePath)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    final lacGlowPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFFFF2A85).withValues(alpha: 0.08),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, width, height));
    canvas.drawPath(lactateAreaPath, lacGlowPaint);

    // Draw ATP Curve (Green)
    final atpPaint = Paint()
      ..color = const Color(0xFF39FF14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(atpPath, atpPaint);

    // Draw SmO2 Curve (Cyan)
    final smo2Paint = Paint()
      ..color = const Color(0xFF5AC8FA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(smo2Path, smo2Paint);

    // Draw Lactate Curve (Pink)
    final lactatePaint = Paint()
      ..color = const Color(0xFFFF2A85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(lactatePath, lactatePaint);

    // Draw Vertical Scrubber Line
    final double scrubX = (scrubMinutes / 90.0) * width;
    final scrubPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(scrubX, 0), Offset(scrubX, height), scrubPaint);

    // Glowing dot at intersection of scrubber with curves
    final double scrubAtpVal =
        (100.0 -
                (100.0 - 32.0) *
                    (1.0 -
                        math.exp(
                          -scrubMinutes * 0.015 * (1.0 + totalLoad / 40.0),
                        )))
            .clamp(32.0, 100.0);
    final double scrubLacVal =
        1.1 + (totalLoad * 0.12) * (1.0 - math.exp(-scrubMinutes * 0.045));
    final double scrubSmo2Val =
        (94.0 -
                (totalLoad * 0.52) * (1.0 - math.exp(-scrubMinutes * 0.03)) +
                4.5 * math.sin(scrubMinutes * 0.35 + animationValue * 4.0))
            .clamp(38.0, 95.0);

    final dotAtp = mapPercent(scrubMinutes, scrubAtpVal);
    final dotLac = mapLactate(scrubMinutes, scrubLacVal);
    final dotSmo2 = mapPercent(scrubMinutes, scrubSmo2Val);

    void drawGlowDot(Offset offset, Color color) {
      canvas.drawCircle(
        offset,
        4.5,
        Paint()
          ..color = color.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0),
      );
      canvas.drawCircle(
        offset,
        2.5,
        Paint()
          ..color = color
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        offset,
        1.0,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.fill,
      );
    }

    drawGlowDot(dotAtp, const Color(0xFF39FF14));
    drawGlowDot(dotSmo2, const Color(0xFF5AC8FA));
    drawGlowDot(dotLac, const Color(0xFFFF2A85));

    // Legend
    void drawLegendItem(Offset offset, String label, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(offset.dx, offset.dy, 4, 4),
          const Radius.circular(1),
        ),
        Paint()..color = color,
      );
      textPainter.text = TextSpan(
        text: label,
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.8),
          fontSize: 6.5,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(offset.dx + 8, offset.dy - 2));
    }

    drawLegendItem(Offset(width - 150, 6), 'ATP', const Color(0xFF39FF14));
    drawLegendItem(Offset(width - 110, 6), 'SmO2', const Color(0xFF5AC8FA));
    drawLegendItem(Offset(width - 70, 6), 'LAKTÁT', const Color(0xFFFF2A85));
  }

  @override
  bool shouldRepaint(covariant _BiochemicalChartPainter oldDelegate) =>
      oldDelegate.scrubMinutes != scrubMinutes ||
      oldDelegate.totalLoad != totalLoad ||
      oldDelegate.animationValue != animationValue;
}

// ── MASSIVE DYNAMIC EXERCISE EXECUTION ANIMATORS WIDGET ───────────────────────
class ExerciseAnimatorWidget extends StatefulWidget {
  final Map<String, dynamic> exercise;

  const ExerciseAnimatorWidget({super.key, required this.exercise});

  @override
  State<ExerciseAnimatorWidget> createState() => _ExerciseAnimatorWidgetState();
}

class _ExerciseAnimatorWidgetState extends State<ExerciseAnimatorWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Container(
            height: 125,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: CustomPaint(
              painter: _ExerciseMovementPainter(
                animationValue: _controller.value,
                exerciseName: widget.exercise['name'] as String,
                targetMuscle: widget.exercise['target'] as String,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExerciseMovementPainter extends CustomPainter {
  final double animationValue;
  final String exerciseName;
  final String targetMuscle;

  _ExerciseMovementPainter({
    required this.animationValue,
    required this.exerciseName,
    required this.targetMuscle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    // Draw background
    final bgPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(12),
      ),
      bgPaint,
    );

    final borderPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, width, height),
        const Radius.circular(12),
      ),
      borderPaint,
    );

    // Grid lines for high-tech HUD look
    final gridPaint = Paint()
      ..color = const Color(0xFF5AC8FA).withValues(alpha: 0.03)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    for (double x = 0; x < width; x += 20) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), gridPaint);
    }
    for (double y = 0; y < height; y += 15) {
      canvas.drawLine(Offset(0, y), Offset(width, y), gridPaint);
    }

    final double phase = animationValue * math.pi * 2;
    final double cycle = 0.5 - 0.5 * math.cos(phase); // 0.0 to 1.0

    // Stick figure paint styles
    final bonePaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    final spinePaint = Paint()
      ..color =
          const Color(0xFF39FF14) // Green for safe spine alignment!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final muscleGlowPaint = Paint()
      ..color = const Color(0xFFFFD700)
          .withValues(alpha: 0.2) // active muscle glow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6.0);

    final nodePaint = Paint()
      ..color = const Color(0xFF5AC8FA)
      ..style = PaintingStyle.fill;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    // Determine the type of exercise to draw
    final String nameLower = exerciseName.toLowerCase();

    if (nameLower.contains('dřep') ||
        nameLower.contains('squat') ||
        nameLower.contains('výpad') ||
        nameLower.contains('lunge')) {
      // SQUAT / LUNGES animation (Side view)
      final double squatFactor = cycle; // 0.0 (standing) to 1.0 (deep squat)

      final Offset ankle = Offset(width * 0.45, height * 0.85);
      final Offset knee = Offset(
        width * 0.45 - 25 * squatFactor,
        height * 0.85 - 35 * (1.0 - squatFactor * 0.4),
      );
      final Offset hip = Offset(
        width * 0.58 - 35 * squatFactor,
        height * 0.55 - 40 * squatFactor,
      );
      final Offset shoulder = Offset(hip.dx - 12 * squatFactor, hip.dy - 35);
      final Offset head = Offset(shoulder.dx + 2, shoulder.dy - 12);

      // Draw Barbell on shoulders!
      final barbellPaint = Paint()
        ..color = const Color(0xFFFF2A85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5;
      final Offset barCen = Offset(shoulder.dx - 4, shoulder.dy + 3);
      canvas.drawLine(
        Offset(barCen.dx - 22, barCen.dy),
        Offset(barCen.dx + 22, barCen.dy),
        barbellPaint,
      );
      canvas.drawCircle(
        Offset(barCen.dx - 22, barCen.dy),
        6,
        Paint()
          ..color = const Color(0xFFFF2A85)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset(barCen.dx + 22, barCen.dy),
        6,
        Paint()
          ..color = const Color(0xFFFF2A85)
          ..style = PaintingStyle.fill,
      );

      // Draw bones
      canvas.drawLine(ankle, knee, bonePaint);
      canvas.drawLine(knee, hip, bonePaint);
      canvas.drawLine(hip, shoulder, spinePaint); // highlighted spine!
      canvas.drawCircle(head, 5.0, nodePaint);

      // Joint nodes
      canvas.drawCircle(ankle, 3.5, nodePaint);
      canvas.drawCircle(knee, 3.5, nodePaint);
      canvas.drawCircle(hip, 3.5, nodePaint);
      canvas.drawCircle(shoulder, 3.5, nodePaint);

      // Active muscle contraction highlights (quads and glutes)
      if (squatFactor > 0.3) {
        canvas.drawCircle(
          Offset((knee.dx + hip.dx) / 2, (knee.dy + hip.dy) / 2),
          12.0,
          muscleGlowPaint,
        );
        textPainter.text = const TextSpan(
          text: 'KONTRAKCE KVADRICEPSŮ',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
      }

      // Biomechanical Angle Arc on knee
      final kneeArcPaint = Paint()
        ..color = const Color(0xFFFFD700)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(knee, 8, kneeArcPaint);

      final int angleVal = (180 - squatFactor * 90).round();
      textPainter.text = TextSpan(
        text: 'ÚHEL: $angleVal°',
        style: const TextStyle(
          color: Color(0xFF5AC8FA),
          fontSize: 6,
          fontWeight: FontWeight.bold,
          fontFamily: 'monospace',
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(knee.dx - 10, knee.dy + 12));

      // Coaching label
      textPainter.text = const TextSpan(
        text: 'PÁTEŘ: BEZPEČNÁ (ROVNÁ)',
        style: TextStyle(
          color: Color(0xFF39FF14),
          fontSize: 7,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(shoulder.dx - 45, shoulder.dy - 22));
    } else if (nameLower.contains('tah') || nameLower.contains('deadlift')) {
      // DEADLIFT animation (Side view)
      final double hingeFactor = cycle; // 0.0 (standing) to 1.0 (bar on floor)

      final Offset ankle = Offset(width * 0.45, height * 0.85);
      final Offset knee = Offset(
        width * 0.45 - 6 * hingeFactor,
        height * 0.85 - 32 + 5 * hingeFactor,
      );
      final Offset hip = Offset(
        width * 0.52 - 18 * hingeFactor,
        height * 0.52 - 16 * hingeFactor,
      );
      final Offset shoulder = Offset(
        hip.dx - 35 * hingeFactor,
        hip.dy - 35 + 18 * hingeFactor,
      );
      final Offset head = Offset(
        shoulder.dx - 8 * hingeFactor,
        shoulder.dy - 10,
      );
      final Offset hand = Offset(
        shoulder.dx + 4 * hingeFactor,
        shoulder.dy + 35 - 5 * hingeFactor,
      );

      // Draw barbell in hand
      final barbellPaint = Paint()
        ..color = const Color(0xFFFF2A85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;
      canvas.drawLine(
        Offset(hand.dx - 16, hand.dy),
        Offset(hand.dx + 16, hand.dy),
        barbellPaint,
      );
      canvas.drawCircle(
        Offset(hand.dx - 16, hand.dy),
        5.5,
        Paint()
          ..color = const Color(0xFFFF2A85)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        Offset(hand.dx + 16, hand.dy),
        5.5,
        Paint()
          ..color = const Color(0xFFFF2A85)
          ..style = PaintingStyle.fill,
      );

      // Draw bones
      canvas.drawLine(ankle, knee, bonePaint);
      canvas.drawLine(knee, hip, bonePaint);
      canvas.drawLine(hip, shoulder, spinePaint); // safe straight spine!
      canvas.drawLine(shoulder, hand, bonePaint);
      canvas.drawCircle(head, 5.0, nodePaint);

      canvas.drawCircle(ankle, 3.5, nodePaint);
      canvas.drawCircle(knee, 3.5, nodePaint);
      canvas.drawCircle(hip, 3.5, nodePaint);
      canvas.drawCircle(shoulder, 3.5, nodePaint);
      canvas.drawCircle(hand, 3.0, nodePaint);

      // Active muscle (Hamstrings and back)
      if (hingeFactor > 0.3) {
        canvas.drawCircle(
          Offset((hip.dx + shoulder.dx) / 2, (hip.dy + shoulder.dy) / 2),
          12.0,
          muscleGlowPaint,
        );
        textPainter.text = const TextSpan(
          text: 'TAH ZADNÍHO ŘETĚZCE',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
      }

      // Straight back indicator line overlay
      final backLinePaint = Paint()
        ..color = const Color(0xFF39FF14).withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawLine(
        hip + const Offset(-5, -5),
        shoulder + const Offset(-5, -5),
        backLinePaint,
      );

      textPainter.text = const TextSpan(
        text: 'PLOCHÁ ZÁDA (OK)',
        style: TextStyle(
          color: Color(0xFF39FF14),
          fontSize: 6.5,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(shoulder.dx - 45, shoulder.dy - 12));
    } else if (nameLower.contains('klik') ||
        nameLower.contains('pushup') ||
        nameLower.contains('plank')) {
      // PUSHUP / PLANK animation (Side view horizontal)
      final double pushFactor = nameLower.contains('plank')
          ? 0.0
          : cycle; // Plank stays static

      final Offset toe = Offset(width * 0.22, height * 0.75);
      final Offset knee = Offset(width * 0.42, height * 0.74);
      final Offset hip = Offset(width * 0.58, height * 0.74 - 8 * pushFactor);
      final Offset shoulder = Offset(
        width * 0.78,
        height * 0.74 - 18 * pushFactor,
      );
      final Offset head = Offset(width * 0.84, height * 0.74 - 18 * pushFactor);
      final Offset hand = Offset(width * 0.78, height * 0.88);

      // Draw floor
      final floorPaint = Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(width * 0.15, height * 0.89),
        Offset(width * 0.85, height * 0.89),
        floorPaint,
      );

      // Draw bones
      canvas.drawLine(toe, knee, bonePaint);
      canvas.drawLine(knee, hip, bonePaint);
      canvas.drawLine(
        hip,
        shoulder,
        spinePaint,
      ); // perfectly straight horizontal spine!

      // Arms krčení
      final Offset elbow = Offset(
        width * 0.74 - 12 * pushFactor,
        height * 0.81 + 3 * pushFactor,
      );
      canvas.drawLine(shoulder, elbow, bonePaint);
      canvas.drawLine(elbow, hand, bonePaint);

      canvas.drawCircle(head, 5.0, nodePaint);
      canvas.drawCircle(toe, 3.5, nodePaint);
      canvas.drawCircle(knee, 3.5, nodePaint);
      canvas.drawCircle(hip, 3.5, nodePaint);
      canvas.drawCircle(shoulder, 3.5, nodePaint);
      canvas.drawCircle(elbow, 3.0, nodePaint);
      canvas.drawCircle(hand, 3.5, nodePaint);

      if (nameLower.contains('plank')) {
        // Plank stability shield glow
        final shieldPaint = Paint()
          ..color = const Color(
            0xFF5AC8FA,
          ).withValues(alpha: 0.08 + 0.04 * math.sin(phase * 2))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(hip, 20 + 4 * math.sin(phase), shieldPaint);

        textPainter.text = const TextSpan(
          text: 'STABILIZACE JÁDRA',
          style: TextStyle(
            color: Color(0xFF5AC8FA),
            fontSize: 7,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
      } else {
        textPainter.text = const TextSpan(
          text: 'PRÁCE PRSŮ A TRICEPSŮ',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
      }

      textPainter.text = const TextSpan(
        text: '100% ZPEVNĚNÝ TRUP',
        style: TextStyle(
          color: Color(0xFF39FF14),
          fontSize: 6.5,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(width * 0.4, height * 0.6));
    } else if (nameLower.contains('shyb') ||
        nameLower.contains('pullup') ||
        nameLower.contains('přítah')) {
      // PULLUP animation (Front view/Side view hanging)
      final double pullFactor = cycle; // 0.0 (hanging) to 1.0 (fully pulled up)

      // Pullup bar
      final barPaint = Paint()
        ..color = Colors.white30
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawLine(
        Offset(width * 0.35, height * 0.18),
        Offset(width * 0.65, height * 0.18),
        barPaint,
      );

      final Offset handL = Offset(width * 0.38, height * 0.18);
      final Offset handR = Offset(width * 0.62, height * 0.18);

      final Offset shoulderL = Offset(
        width * 0.42,
        height * 0.42 - 28 * pullFactor,
      );
      final Offset shoulderR = Offset(
        width * 0.58,
        height * 0.42 - 28 * pullFactor,
      );
      final Offset head = Offset(width * 0.5, height * 0.32 - 28 * pullFactor);
      final Offset hip = Offset(width * 0.5, height * 0.68 - 28 * pullFactor);

      // Knees bent backward
      final Offset kneeL = Offset(
        width * 0.45,
        height * 0.88 - 28 * pullFactor,
      );
      final Offset kneeR = Offset(
        width * 0.55,
        height * 0.88 - 28 * pullFactor,
      );

      // Elbows bent
      final Offset elbowL = Offset(
        width * 0.36 + 6 * pullFactor,
        height * 0.32 - 6 * pullFactor,
      );
      final Offset elbowR = Offset(
        width * 0.64 - 6 * pullFactor,
        height * 0.32 - 6 * pullFactor,
      );

      // Draw bones
      canvas.drawLine(shoulderL, shoulderR, bonePaint);
      canvas.drawLine(
        Offset(width * 0.5, shoulderL.dy),
        hip,
        spinePaint,
      ); // highlighted back/spine!
      canvas.drawLine(hip, kneeL, bonePaint);
      canvas.drawLine(hip, kneeR, bonePaint);

      // Left arm
      canvas.drawLine(handL, elbowL, bonePaint);
      canvas.drawLine(elbowL, shoulderL, bonePaint);

      // Right arm
      canvas.drawLine(handR, elbowR, bonePaint);
      canvas.drawLine(elbowR, shoulderR, bonePaint);

      canvas.drawCircle(head, 5.0, nodePaint);
      canvas.drawCircle(handL, 3.0, nodePaint);
      canvas.drawCircle(handR, 3.0, nodePaint);
      canvas.drawCircle(shoulderL, 3.5, nodePaint);
      canvas.drawCircle(shoulderR, 3.5, nodePaint);
      canvas.drawCircle(elbowL, 3.0, nodePaint);
      canvas.drawCircle(elbowR, 3.0, nodePaint);
      canvas.drawCircle(hip, 3.5, nodePaint);

      // Active latissimus muscles
      if (pullFactor > 0.3) {
        canvas.drawCircle(
          Offset(width * 0.5, (shoulderL.dy + hip.dy) / 2),
          14.0,
          muscleGlowPaint,
        );
        textPainter.text = const TextSpan(
          text: 'KONTRAKCE ŠIROKÉHO ZÁDOVÉHO SVALU',
          style: TextStyle(
            color: Color(0xFFFFD700),
            fontSize: 6.5,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
      }

      if (pullFactor > 0.8) {
        textPainter.text = const TextSpan(
          text: 'BRADA NAD HRAZDU (OK)',
          style: TextStyle(
            color: Color(0xFF39FF14),
            fontSize: 7,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(canvas, Offset(width * 0.5 - 45, head.dy - 16));
      }
    } else if (nameLower.contains('výpon') || nameLower.contains('calf')) {
      // CALF RAISES animation (Close up of foot/ankle)
      final double raise = cycle;

      // Draw step platform
      final stepPaint = Paint()
        ..color = Colors.white30
        ..style = PaintingStyle.fill;
      canvas.drawRect(
        Rect.fromLTWH(width * 0.38, height * 0.72, width * 0.45, 15),
        stepPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(width * 0.38, height * 0.72, width * 0.45, 15),
        borderPaint,
      );

      // Foot skeletal structure
      final Offset heel = Offset(width * 0.30, height * 0.76 - 22 * raise);
      final Offset ballOfFoot = Offset(width * 0.48, height * 0.71);
      final Offset toes = Offset(width * 0.56, height * 0.71);
      final Offset ankle = Offset(width * 0.38, height * 0.58 - 25 * raise);
      final Offset shinMid = Offset(width * 0.36, height * 0.28 - 25 * raise);

      // Draw bones
      canvas.drawLine(shinMid, ankle, bonePaint);
      canvas.drawLine(ankle, heel, bonePaint);
      canvas.drawLine(heel, ballOfFoot, bonePaint);
      canvas.drawLine(ballOfFoot, toes, bonePaint);
      canvas.drawLine(ankle, ballOfFoot, bonePaint); // arch

      canvas.drawCircle(shinMid, 3.5, nodePaint);
      canvas.drawCircle(ankle, 3.5, nodePaint);
      canvas.drawCircle(heel, 3.5, nodePaint);
      canvas.drawCircle(ballOfFoot, 3.5, nodePaint);
      canvas.drawCircle(toes, 3.0, nodePaint);

      // Achilles tendon highlighted!
      final achillesPaint = Paint()
        ..color = const Color(0xFFFF8C00)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawLine(Offset(ankle.dx - 3, ankle.dy - 12), heel, achillesPaint);

      // Active calves muscle
      canvas.drawCircle(
        Offset((ankle.dx + shinMid.dx) / 2, (ankle.dy + shinMid.dy) / 2),
        10.0,
        muscleGlowPaint,
      );
      textPainter.text = const TextSpan(
        text: 'TAH ACHILLOVY ŠLACHY',
        style: TextStyle(
          color: Color(0xFFFF8C00),
          fontSize: 6.5,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));

      textPainter.text = const TextSpan(
        text: 'ROZSAH POHYBU (STREČINK)',
        style: TextStyle(
          color: Color(0xFF5AC8FA),
          fontSize: 6.5,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(width * 0.45, height * 0.85));
    } else {
      // DEFAULT fallback animation (Generic Standing Bicep Curl / Joint motion)
      final Offset feet = Offset(width * 0.5, height * 0.85);
      final Offset hip = Offset(width * 0.5, height * 0.55);
      final Offset shoulder = Offset(width * 0.5, height * 0.32);
      final Offset head = Offset(width * 0.5, height * 0.20);
      final Offset elbow = Offset(width * 0.42, height * 0.43);

      // Hand curls dumbbell up/down
      final double handAngle = cycle * math.pi * 0.7;
      final Offset hand = Offset(
        elbow.dx + 25 * math.sin(handAngle),
        elbow.dy + 25 * math.cos(handAngle),
      );

      // Draw bones
      canvas.drawLine(feet, hip, bonePaint);
      canvas.drawLine(hip, shoulder, spinePaint);
      canvas.drawLine(shoulder, elbow, bonePaint);
      canvas.drawLine(elbow, hand, bonePaint);
      canvas.drawCircle(head, 5.0, nodePaint);

      canvas.drawCircle(feet, 3.5, nodePaint);
      canvas.drawCircle(hip, 3.5, nodePaint);
      canvas.drawCircle(shoulder, 3.5, nodePaint);
      canvas.drawCircle(elbow, 3.0, nodePaint);
      canvas.drawCircle(hand, 3.5, nodePaint);

      // Dumbbell in hand
      final weightPaint = Paint()..color = const Color(0xFFFF2A85);
      canvas.drawCircle(hand, 4.0, weightPaint);
      canvas.drawLine(
        hand + const Offset(-6, 0),
        hand + const Offset(6, 0),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 1.0,
      );

      textPainter.text = const TextSpan(
        text: 'DYNAMICKÁ KOORDINACE POHYBU',
        style: TextStyle(
          color: Color(0xFF5AC8FA),
          fontSize: 7,
          fontWeight: FontWeight.bold,
        ),
      );
      textPainter.layout();
      textPainter.paint(canvas, Offset(width * 0.08, height * 0.15));
    }
  }

  @override
  bool shouldRepaint(covariant _ExerciseMovementPainter oldDelegate) =>
      oldDelegate.animationValue != animationValue ||
      oldDelegate.exerciseName != exerciseName ||
      oldDelegate.targetMuscle != targetMuscle;
}
