using UnityEngine;
using RunCyra.Athlete;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Biomechanical Muscle Flexing & Bulge Solver.
    /// Deforms thigh (quads/hamstrings) and shin (calves) bones procedurally based on athletic workload and stride cycle.
    /// Triggers physical muscle jiggling (damping wave) on foot ground strikes,
    /// and feeds subdermal skin strain/redness parameters into the PBR shader.
    /// </summary>
    [RequireComponent(typeof(AthleteProceduralAnimation))]
    public class BiomechanicalMuscleSolver : MonoBehaviour
    {
        [Header("Muscle Deformation Tuning")]
        [Range(0f, 0.3f)] public float maxBulgeAmount = 0.15f;      // Width expansion (+X and +Z)
        [Range(0f, 0.1f)] public float maxCompressionAmount = 0.04f; // Length contraction (-Y)
        public float stanceSmoothTime = 0.08f;

        [Header("Landing Impact Jiggle")]
        public float jiggleFrequency = 24f; // Hz of muscle oscillation
        public float jiggleDecayRate = 12f; // Dampening speed

        [Header("Subcutaneous Tension")]
        [Range(0f, 2f)] public float strainMultiplier = 1.0f;

        [Header("Biomechanical Live Telemetry")]
        public float leftLegPower;
        public float rightLegPower;
        public float tendonElasticity = 1.0f;

        // ── Private Cache ────────────────────────────────────────────────────────
        private AthleteProceduralAnimation _animationRig;
        private AthleteSkinShaderManager _skinManager;
        private SkinnedMeshRenderer _bodyRenderer;
        private MaterialPropertyBlock _mpb;

        // Rest scales
        private Vector3 _baseThighLScale = Vector3.one;
        private Vector3 _baseThighRScale = Vector3.one;
        private Vector3 _baseShinLScale = Vector3.one;
        private Vector3 _baseShinRScale = Vector3.one;

        // Stance states
        private bool _wasLeftStance = false;
        private bool _wasRightStance = false;

        // Jiggle states
        private float _leftJiggleIntensity = 0f;
        private float _rightJiggleIntensity = 0f;
        private float _leftJiggleTime = 0f;
        private float _rightJiggleTime = 0f;

        // Smooth targets
        private float _leftStanceWeight = 0f;
        private float _rightStanceWeight = 0f;
        private float _leftStanceVel = 0f;
        private float _rightStanceVel = 0f;

        private static readonly int SkinStrainId = Shader.PropertyToID("_SkinStrain");

        /// <summary>Loads DNA splicing values from WorldGameState.</summary>
        public void LoadGeneticProfile(WorldGameState state)
        {
            if (state == null) return;

            // Scale maxBulgeAmount (0.15f to 0.27f) and strainMultiplier (1.0 to 1.6) with mstnLevel (1 to 5)
            maxBulgeAmount = Mathf.Clamp(0.15f + (state.mstnLevel - 1) * 0.03f, 0.15f, 0.27f);
            strainMultiplier = Mathf.Clamp(1.0f + (state.mstnLevel - 1) * 0.15f, 1.0f, 1.6f);

            // Scale jiggleFrequency (24Hz to 36Hz) and reduce stanceSmoothTime (0.08s down to 0.05s) with actn3Level (1 to 5)
            jiggleFrequency = Mathf.Clamp(24f + (state.actn3Level - 1) * 3f, 24f, 36f);
            stanceSmoothTime = Mathf.Clamp(0.08f - (state.actn3Level - 1) * 0.0075f, 0.05f, 0.08f);
        }

        private void Awake()
        {
            _animationRig = GetComponent<AthleteProceduralAnimation>();
            _skinManager = GetComponent<AthleteSkinShaderManager>();
            _mpb = new MaterialPropertyBlock();
        }

        private void Start()
        {
            // Capture base bone scales to ensure non-destructive scaling
            if (_animationRig != null)
            {
                if (_animationRig.thighL) _baseThighLScale = _animationRig.thighL.localScale;
                if (_animationRig.thighR) _baseThighRScale = _animationRig.thighR.localScale;
                if (_animationRig.shinL) _baseShinLScale = _animationRig.shinL.localScale;
                if (_animationRig.shinR) _baseShinRScale = _animationRig.shinR.localScale;
            }

            var applicator = GetComponent<KitMaterialApplicator>();
            if (applicator != null && applicator.bodyRenderer != null)
            {
                _bodyRenderer = applicator.bodyRenderer;
            }
        }

        private void Update()
        {
            if (_animationRig == null) return;

            float dt = Time.deltaTime;
            float speed = _animationRig.speed;
            float effort = _animationRig.effort;
            float fatigue = _animationRig.fatigue;

            // 1. Stance Phase Recognition (Sin phase < 0 represents left foot push/weight-bearing, >=0 is right foot)
            float phaseSin = Mathf.Sin(_animationRig.Phase);
            bool leftStance = phaseSin < 0f && speed > 1f && !_animationRig.inBlocks;
            bool rightStance = phaseSin >= 0f && speed > 1f && !_animationRig.inBlocks;

            // 2. Ground Strike Impact Detection -> Trigger Damped Jiggles
            if (leftStance && !_wasLeftStance)
            {
                _leftJiggleIntensity = 0.85f * (speed / 11f); // harder strike at sprint speeds
                _leftJiggleTime = 0f;
            }
            if (rightStance && !_wasRightStance)
            {
                _rightJiggleIntensity = 0.85f * (speed / 11f);
                _rightJiggleTime = 0f;
            }

            _wasLeftStance = leftStance;
            _wasRightStance = rightStance;

            // 3. Update Damped Oscillations (ODE spring Jiggle simulation)
            if (_leftJiggleIntensity > 0.01f)
            {
                _leftJiggleTime += dt;
                _leftJiggleIntensity = Mathf.MoveTowards(_leftJiggleIntensity, 0f, dt * jiggleDecayRate * 0.5f);
            }
            if (_rightJiggleIntensity > 0.01f)
            {
                _rightJiggleTime += dt;
                _rightJiggleIntensity = Mathf.MoveTowards(_rightJiggleIntensity, 0f, dt * jiggleDecayRate * 0.5f);
            }

            float leftJiggleFactor = Mathf.Sin(_leftJiggleTime * jiggleFrequency * Mathf.PI * 2f) * _leftJiggleIntensity * Mathf.Exp(-jiggleDecayRate * _leftJiggleTime);
            float rightJiggleFactor = Mathf.Sin(_rightJiggleTime * jiggleFrequency * Mathf.PI * 2f) * _rightJiggleIntensity * Mathf.Exp(-jiggleDecayRate * _rightJiggleTime);

            // 4. Smooth Stance Weighting (muscles take a few milliseconds to contract and absorb force)
            _leftStanceWeight = Mathf.SmoothDamp(_leftStanceWeight, leftStance ? 1f : 0f, ref _leftStanceVel, stanceSmoothTime);
            _rightStanceWeight = Mathf.SmoothDamp(_rightStanceWeight, rightStance ? 1f : 0f, ref _rightStanceVel, stanceSmoothTime);

            // 5. Apply Procedural Deformations to Rig Transforms
            // Bulging expands sideways (X and Z) and contracts vertically (Y)
            float overallLoad = effort * (1f + fatigue * 0.4f);

            ApplyMuscleScale(_animationRig.thighL, _baseThighLScale, _leftStanceWeight, leftJiggleFactor, overallLoad);
            ApplyMuscleScale(_animationRig.thighR, _baseThighRScale, _rightStanceWeight, rightJiggleFactor, overallLoad);
            ApplyMuscleScale(_animationRig.shinL, _baseShinLScale, _leftStanceWeight, leftJiggleFactor, overallLoad * 0.8f);
            ApplyMuscleScale(_animationRig.shinR, _baseShinRScale, _rightStanceWeight, rightJiggleFactor, overallLoad * 0.8f);

            // 6. Calculate Biomechanical Live Telemetry
            leftLegPower = _leftStanceWeight * effort * speed * 120f;
            rightLegPower = _rightStanceWeight * effort * speed * 120f;
            tendonElasticity = RunCyra.Athlete.GearSynergySolver.Instance != null 
                ? RunCyra.Athlete.GearSynergySolver.Instance.muscleElasticityFactor 
                : 1.0f;

            // 7. Drive Subcutaneous Skin Tension in PBR Shader (reddening of muscle bellies)
            // Retrieve blood lactate from MetabolicBioSolver to flush red under high metabolic fatigue
            var bioSolver = GetComponent<MetabolicBioSolver>();
            float lactateFactor = 0f;
            if (bioSolver != null)
            {
                lactateFactor = Mathf.Clamp01((bioSolver.bloodLactate - 1.2f) / (bioSolver.maxLactateThreshold - 1.2f));
            }

            float targetStrain = Mathf.Max(_leftStanceWeight, _rightStanceWeight) * overallLoad * strainMultiplier;
            targetStrain = Mathf.Max(targetStrain, lactateFactor * 2.0f); // severe reddening at high lactate

            if (_bodyRenderer != null)
            {
                _bodyRenderer.GetPropertyBlock(_mpb);
                _mpb.SetFloat(SkinStrainId, targetStrain);
                _bodyRenderer.SetPropertyBlock(_mpb);

                // Pose Space Deformation (PSD): Drive BlendShapes if present on Mesh
                if (_bodyRenderer.sharedMesh != null)
                {
                    int quadLIdx = _bodyRenderer.sharedMesh.GetBlendShapeIndex("quad_flex_L");
                    int quadRIdx = _bodyRenderer.sharedMesh.GetBlendShapeIndex("quad_flex_R");
                    int calfLIdx = _bodyRenderer.sharedMesh.GetBlendShapeIndex("calf_flex_L");
                    int calfRIdx = _bodyRenderer.sharedMesh.GetBlendShapeIndex("calf_flex_R");

                    if (quadLIdx >= 0) _bodyRenderer.SetBlendShapeWeight(quadLIdx, _leftStanceWeight * overallLoad * 100f);
                    if (quadRIdx >= 0) _bodyRenderer.SetBlendShapeWeight(quadRIdx, _rightStanceWeight * overallLoad * 100f);
                    if (calfLIdx >= 0) _bodyRenderer.SetBlendShapeWeight(calfLIdx, _leftStanceWeight * overallLoad * 80f);
                    if (calfRIdx >= 0) _bodyRenderer.SetBlendShapeWeight(calfRIdx, _rightStanceWeight * overallLoad * 80f);
                }
            }
        }

        private void ApplyMuscleScale(Transform t, Vector3 baseScale, float stanceWeight, float jiggle, float load)
        {
            if (t == null) return;

            // Stance bulge: width expands, length contracts
            float bulge = 1.0f + maxBulgeAmount * stanceWeight * load + jiggle * 0.05f;
            float compression = 1.0f - maxCompressionAmount * stanceWeight * load - jiggle * 0.02f;

            Vector3 deformed = new Vector3(
                baseScale.x * bulge,
                baseScale.y * compression,
                baseScale.z * bulge
            );

            t.localScale = deformed;
        }

        /// <summary>
        /// Unit-test helper to check active muscles are bulging under weight-bearing.
        /// </summary>
        public float GetActiveBulgeForTest()
        {
            return Mathf.Max(_leftStanceWeight, _rightStanceWeight) * maxBulgeAmount;
        }
    }
}
