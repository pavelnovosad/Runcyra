using UnityEngine;

namespace RunCyra.Athlete
{
    public enum AthleteSkinTier
    {
        Standard,
        CyberSyndicate,
        BioOrganic,
        GoldenLegend,
        CarbonNanoExo,
        AstralAurora,
        SolarFlare
    }

    /// <summary>
    /// Manages real-time PBR material property updates, custom skin shaders,
    /// dynamic wind forces, and high-fidelity ponytail spring-damper physics solver.
    /// </summary>
    [RequireComponent(typeof(KitMaterialApplicator))]
    public class AthleteSkinShaderManager : MonoBehaviour
    {
        [Header("Skin Identity")]
        public AthleteSkinTier activeSkinTier = AthleteSkinTier.Standard;
        public string equippedSkinId = "standard_00";

        [Header("References")]
        public SkinnedMeshRenderer bodyRenderer;
        public SkinnedMeshRenderer accessoryRenderer;
        public ParticleSystem goldDustParticles;

        [Header("Biometrics Sync")]
        [Range(60, 200)] public float heartRate = 72f;
        [Range(0, 20)]  public float bloodLactate = 1.2f;
        [Range(0, 1)]   public float effort = 0f;

        [Header("Hair Wind Physics Tuning")]
        public Transform ponytailBone;
        public Transform hairBraidL;
        public Transform hairBraidR;
        [Range(0.01f, 0.5f)] public float dampingRatio = 0.25f; // \zeta
        [Range(1f, 30f)]     public float naturalFreq = 12f;     // \omega_n
        public float windForceConstant = 0.08f;                 // k_{wind}
        public Vector3 localWindDirection = Vector3.back;

        // ── Shader Property IDs ──────────────────────────────────────────────────
        private static readonly int EmissiveColorId   = Shader.PropertyToID("_EmissiveColor");
        private static readonly int EmissiveIntensity = Shader.PropertyToID("_EmissiveIntensity");
        private static readonly int ATPFlowRateId     = Shader.PropertyToID("_ATPFlowRate");
        private static readonly int LobeGlossBoostId   = Shader.PropertyToID("_LobeGlossBoost");
        private static readonly int MetallicStrengthId = Shader.PropertyToID("_MetallicStrength");
        private static readonly int SSSRadiusId        = Shader.PropertyToID("_SSSRadius");
        private static readonly int SSSColorId         = Shader.PropertyToID("_SSSColor");
        private static readonly int SweatAmountId      = Shader.PropertyToID("_SweatAmount");
        private static readonly int MudAmountId        = Shader.PropertyToID("_MudAmount");
        private static readonly int VeinNormalStrengthId = Shader.PropertyToID("_VeinNormalStrength");
        private static readonly int MicroPoreScaleId   = Shader.PropertyToID("_MicroPoreScale");
        private static readonly int SweatDripSpeedId   = Shader.PropertyToID("_SweatDripSpeed");

        // ── Private Physics Solver State ──────────────────────────────────────────
        private Vector3 _ponytailAngle;        // Current rotation angles (Euler)
        private Vector3 _ponytailAngVel;       // Angular velocity
        private Vector3 _braidLAngle;
        private Vector3 _braidLAngVel;
        private Vector3 _braidRAngle;
        private Vector3 _braidRAngVel;

        private MaterialPropertyBlock _mpb;
        private KitMaterialApplicator _kitApplicator;
        private AthleteProceduralAnimation _animationRig;
        private MetabolicBioSolver _bioSolver;

        private Quaternion _restPonytail;
        private Quaternion _restBraidL;
        private Quaternion _restBraidR;

        private float _timeAccumulator = 0f;
        private float _mudAmount = 0f;
        private float _accumulatedSweat = 0f;
        private float _breathTimer = 0f;
        private static Material _particleMat;

        void Awake()
        {
            _mpb = new MaterialPropertyBlock();
            _kitApplicator = GetComponent<KitMaterialApplicator>();
            _animationRig = GetComponent<AthleteProceduralAnimation>();
            _bioSolver = GetComponent<MetabolicBioSolver>();

            if (bodyRenderer == null && _kitApplicator != null)
            {
                bodyRenderer = _kitApplicator.bodyRenderer;
            }
            if (accessoryRenderer == null && _kitApplicator != null)
            {
                accessoryRenderer = _kitApplicator.accessoryRenderer;
            }

            // Capture rest poses of hair transforms if bound
            if (ponytailBone != null) _restPonytail = ponytailBone.localRotation;
            if (hairBraidL != null) _restBraidL = hairBraidL.localRotation;
            if (hairBraidR != null) _restBraidR = hairBraidR.localRotation;
        }

        void Start()
        {
            ApplySkinSetup();
        }

        void Update()
        {
            _timeAccumulator += Time.deltaTime;

            UpdateBiometricsFromRig();
            UpdateShaderParameters();
            UpdateHairPhysics(Time.deltaTime);
            UpdateGoldDustEmission();
            UpdateColdBreath(Time.deltaTime);
        }

        // ── Skin Setup & Dynamic Swapping ──────────────────────────────────────────
        /// <summary>Called when Flutter bridge notifies that a new skin is equipped.</summary>
        public void SetEquippedSkin(string skinId)
        {
            equippedSkinId = skinId;
            switch (skinId.ToLowerInvariant())
            {
                case "cyber_syndicate":
                    activeSkinTier = AthleteSkinTier.CyberSyndicate;
                    break;
                case "bio_resonant":
                case "bio_organic":
                    activeSkinTier = AthleteSkinTier.BioOrganic;
                    break;
                case "golden_legend":
                    activeSkinTier = AthleteSkinTier.GoldenLegend;
                    break;
                case "carbon_exo":
                case "carbon_nano":
                    activeSkinTier = AthleteSkinTier.CarbonNanoExo;
                    break;
                default:
                    activeSkinTier = AthleteSkinTier.Standard;
                    break;
            }

            ApplySkinSetup();
        }

        private void ApplySkinSetup()
        {
            if (bodyRenderer == null) return;
            if (_mpb == null) _mpb = new MaterialPropertyBlock();
            bodyRenderer.GetPropertyBlock(_mpb);
            _mpb.SetFloat(MudAmountId, _mudAmount);

            switch (activeSkinTier)
            {
                case AthleteSkinTier.CyberSyndicate:
                    _mpb.SetColor(EmissiveColorId, Color.cyan * 1.5f);
                    _mpb.SetFloat(EmissiveIntensity, 2.0f);
                    _mpb.SetFloat(SSSRadiusId, 0.2f); // Cybernetic skin has very little flesh SSS
                    break;
                case AthleteSkinTier.BioOrganic:
                    _mpb.SetColor(EmissiveColorId, new Color(0.12f, 0.8f, 0.42f, 1f));
                    _mpb.SetFloat(EmissiveIntensity, 0.8f);
                    _mpb.SetFloat(SSSRadiusId, 1.4f); // High subcutaneous light scattering
                    break;
                case AthleteSkinTier.GoldenLegend:
                    _mpb.SetColor(EmissiveColorId, new Color(1.0f, 0.72f, 0.05f, 1f));
                    _mpb.SetFloat(EmissiveIntensity, 0.4f);
                    _mpb.SetFloat(MetallicStrengthId, 1.0f);
                    _mpb.SetFloat(LobeGlossBoostId, 0.45f);
                    break;
                case AthleteSkinTier.CarbonNanoExo:
                    _mpb.SetColor(EmissiveColorId, Color.red * 0.4f);
                    _mpb.SetFloat(EmissiveIntensity, 0.6f);
                    _mpb.SetFloat(MetallicStrengthId, 0.85f);
                    break;
                default:
                    _mpb.SetFloat(EmissiveIntensity, 0.0f);
                    _mpb.SetFloat(MetallicStrengthId, 0.05f);
                    break;
            }

            bodyRenderer.SetPropertyBlock(_mpb);
        }

        private void UpdateBiometricsFromRig()
        {
            if (_animationRig == null) return;

            effort = _animationRig.effort;
            if (_bioSolver != null)
            {
                bloodLactate = _bioSolver.bloodLactate;
                heartRate = Mathf.Lerp(65f, 160f, effort) + Mathf.Lerp(0f, 35f, _animationRig.fatigue);
            }
            else
            {
                heartRate = Mathf.Lerp(65f, 195f, effort);
                bloodLactate = Mathf.Lerp(1.2f, 16.5f, _animationRig.fatigue);
            }
        }

        private void UpdateShaderParameters()
        {
            if (bodyRenderer == null) return;
            if (_mpb == null) _mpb = new MaterialPropertyBlock();
            bodyRenderer.GetPropertyBlock(_mpb);
            _mpb.SetFloat(MudAmountId, _mudAmount);

            // Generic biomechanic dynamic sweat and pulsing feedback across ALL skin tiers
            float freqHz = heartRate / 60.0f;
            float pulseValue = 0.5f + 0.5f * Mathf.Sin(_timeAccumulator * freqHz * 2.0f * Mathf.PI);
            float fatigueVal = _animationRig != null ? _animationRig.fatigue : effort;
            float vascularFlow = Mathf.Clamp01(effort * 0.4f + fatigueVal * 0.6f);

            // Sweat rate based on effort and fatigue, multiplied by 3 if weather is desert_heat
            float sweatRate = 0.015f * (effort * 0.4f + fatigueVal * 0.6f);
            float weatherFactor = 1.0f;
            var weather = WeatherRenderer.Instance;
            if (weather != null && weather.ActiveWeatherCondition.ToLowerInvariant().Contains("heat"))
            {
                weatherFactor = 3.0f;
            }
            _accumulatedSweat = Mathf.Clamp01(_accumulatedSweat + sweatRate * weatherFactor * Time.deltaTime);

            if (_kitApplicator != null)
            {
                _kitApplicator.SetHeartBiometrics(pulseValue, vascularFlow);
                _kitApplicator.SetSweatFactor(_accumulatedSweat);
            }

            _mpb.SetFloat(SweatAmountId, _accumulatedSweat);

            // Subsurface Scattering and Micro-Pore detail properties for AAA photorealism
            float sssRadius = Mathf.Lerp(0.02f, 0.08f, vascularFlow);
            Color sssColor = Color.Lerp(new Color(0.9f, 0.4f, 0.3f), new Color(1.0f, 0.2f, 0.15f), vascularFlow);
            float veinStrength = Mathf.Clamp01((bloodLactate - 2.0f) / 10.0f) * effort;
            float dripSpeed = 0.5f + _accumulatedSweat * 1.5f;

            _mpb.SetFloat(SSSRadiusId, sssRadius);
            _mpb.SetColor(SSSColorId, sssColor);
            _mpb.SetFloat(VeinNormalStrengthId, veinStrength);
            _mpb.SetFloat(MicroPoreScaleId, 64.0f);
            _mpb.SetFloat(SweatDripSpeedId, dripSpeed);

            switch (activeSkinTier)
            {
                case AthleteSkinTier.CyberSyndicate:
                    // Pulse glowing neon tracks in sync with calculated heart rate frequency
                    float pulseFreq = (heartRate / 60.0f) * 2.0f * Mathf.PI;
                    float neonPulse = 0.5f + 0.5f * Mathf.Sin(_timeAccumulator * pulseFreq);
                    _mpb.SetColor(EmissiveColorId, Color.cyan * neonPulse * 2.5f);
                    break;

                case AthleteSkinTier.BioOrganic:
                    // Dynamic ATP speed of energy flow grows with effort and lactate
                    float flowRate = Mathf.Lerp(0.5f, 4.2f, effort) + bloodLactate * 0.1f;
                    _mpb.SetFloat(ATPFlowRateId, flowRate);
                    // Wetness/sweat increases skin specularity and metallic reflections
                    float specVal = Mathf.Lerp(0.2f, 0.6f, _accumulatedSweat);
                    float metVal = Mathf.Lerp(0.1f, 0.45f, _accumulatedSweat);
                    _mpb.SetFloat(LobeGlossBoostId, specVal);
                    _mpb.SetFloat(MetallicStrengthId, metVal);
                    break;

                case AthleteSkinTier.GoldenLegend:
                    // Shimmering golden specular highlights
                    float shimmer = 0.95f + 0.05f * Mathf.Sin(_timeAccumulator * 12.0f);
                    _mpb.SetFloat(MetallicStrengthId, 1.0f * shimmer);
                    break;

                case AthleteSkinTier.CarbonNanoExo:
                    // Real-time sweat accumulation increases shine of carbon fibers
                    break;

                case AthleteSkinTier.AstralAurora:
                    // Cosmic color shift pulsing between cyan, violet, and magenta
                    float auroraHue = Mathf.Repeat(_timeAccumulator * 0.25f, 1.0f);
                    Color auroraColor = Color.HSVToRGB(auroraHue, 0.85f, 2.0f);
                    _mpb.SetColor(EmissiveColorId, auroraColor);
                    break;

                case AthleteSkinTier.SolarFlare:
                    // Solar heat flare pulsing with effort and cardiac stress
                    Color flareColor = Color.Lerp(new Color(1.0f, 0.35f, 0.0f), new Color(1.0f, 0.9f, 0.1f), effort) * (1.5f + effort * 2.0f);
                    _mpb.SetColor(EmissiveColorId, flareColor);
                    break;

                default: // Standard
                    // Wetness/sweat increases skin specularity and metallic reflections
                    float spec = Mathf.Lerp(0.05f, 0.45f, _accumulatedSweat);
                    float metal = Mathf.Lerp(0.05f, 0.35f, _accumulatedSweat);
                    _mpb.SetFloat(LobeGlossBoostId, spec);
                    _mpb.SetFloat(MetallicStrengthId, metal);
                    break;
            }

            bodyRenderer.SetPropertyBlock(_mpb);
        }
 
        /// <summary>Update mud splatter factor during race.</summary>
        public void SetMudAmount(float amount)
        {
            _mudAmount = amount;
            if (bodyRenderer != null)
            {
                if (_mpb == null) _mpb = new MaterialPropertyBlock();
                bodyRenderer.GetPropertyBlock(_mpb);
                _mpb.SetFloat(MudAmountId, _mudAmount);
                bodyRenderer.SetPropertyBlock(_mpb);
            }
        }

        // ── 2nd Order Spring-Damper Hair Wind Physics Solver ─────────────────────
        private void UpdateHairPhysics(float dt)
        {
            if (dt <= 0f) return;

            // Cap dt to prevent spring explosions at frame drops
            dt = Mathf.Min(dt, 0.03f);

            // Compute relative velocity (runner motion speed + simple wind force)
            float runnerSpeed = _animationRig != null ? _animationRig.speed : 0f;
            Vector3 relVel = localWindDirection.normalized * (runnerSpeed + 2.5f);

            // Force magnitude: k_wind * V_rel^2
            float windForce = windForceConstant * relVel.sqrMagnitude;

            // Solve ponytail spring using ODE: \theta'' + 2\zeta\omega_n \theta' + \omega_n^2 \theta = F_wind
            if (ponytailBone != null)
            {
                Vector3 targetAngle = new Vector3(windForce, 0f, 0f);

                // Spring force: -\omega_n^2 * (\theta - \theta_{target})
                Vector3 springForce = -Mathf.Pow(naturalFreq, 2) * (_ponytailAngle - targetAngle);
                
                // Damping force: -2 * \zeta * \omega_n * \theta'
                Vector3 dampForce = -2.0f * dampingRatio * naturalFreq * _ponytailAngVel;

                // Acceleration
                Vector3 angAcc = springForce + dampForce;

                // Integrate
                _ponytailAngVel += angAcc * dt;
                _ponytailAngle += _ponytailAngVel * dt;

                // Clamp angles to look biomechanically natural
                _ponytailAngle.x = Mathf.Clamp(_ponytailAngle.x, -5f, 75f);
                _ponytailAngle.y = Mathf.Clamp(_ponytailAngle.y, -30f, 30f);
                _ponytailAngle.z = Mathf.Clamp(_ponytailAngle.z, -15f, 15f);

                ponytailBone.localRotation = _restPonytail * Quaternion.Euler(_ponytailAngle);
            }

            // Solve Left Braid
            if (hairBraidL != null)
            {
                Vector3 targetAngle = new Vector3(windForce * 0.4f, 0f, -windForce * 0.1f);
                Vector3 springForce = -Mathf.Pow(naturalFreq * 1.2f, 2) * (_braidLAngle - targetAngle);
                Vector3 dampForce = -2.0f * dampingRatio * (naturalFreq * 1.2f) * _braidLAngVel;
                Vector3 angAcc = springForce + dampForce;

                _braidLAngVel += angAcc * dt;
                _braidLAngle += _braidLAngVel * dt;

                _braidLAngle.x = Mathf.Clamp(_braidLAngle.x, -5f, 40f);
                _braidLAngle.z = Mathf.Clamp(_braidLAngle.z, -30f, 10f);

                hairBraidL.localRotation = _restBraidL * Quaternion.Euler(_braidLAngle);
            }

            // Solve Right Braid
            if (hairBraidR != null)
            {
                Vector3 targetAngle = new Vector3(windForce * 0.4f, 0f, windForce * 0.1f);
                Vector3 springForce = -Mathf.Pow(naturalFreq * 1.2f, 2) * (_braidRAngle - targetAngle);
                Vector3 dampForce = -2.0f * dampingRatio * (naturalFreq * 1.2f) * _braidRAngVel;
                Vector3 angAcc = springForce + dampForce;

                _braidRAngVel += angAcc * dt;
                _braidRAngle += _braidRAngVel * dt;

                _braidRAngle.x = Mathf.Clamp(_braidRAngle.x, -5f, 40f);
                _braidRAngle.z = Mathf.Clamp(_braidRAngle.z, -10f, 30f);

                hairBraidR.localRotation = _restBraidR * Quaternion.Euler(_braidRAngle);
            }
        }

        private void UpdateGoldDustEmission()
        {
            if (goldDustParticles == null) return;

            var emission = goldDustParticles.emission;
            if (activeSkinTier == AthleteSkinTier.GoldenLegend && _animationRig != null && _animationRig.speed > 1.0f)
            {
                emission.enabled = true;
                
                // Scale particle flow with athlete running speed
                var rate = goldDustParticles.emission.rateOverTime;
                rate.constant = Mathf.Lerp(10f, 65f, _animationRig.speed / 12.0f);
            }
            else
            {
                emission.enabled = false;
            }
        }

        private void UpdateColdBreath(float dt)
        {
            var weather = WeatherRenderer.Instance;
            bool isCold = false;
            if (weather != null)
            {
                string cond = weather.ActiveWeatherCondition.ToLowerInvariant();
                if (cond.Contains("frost") || cond.Contains("cold") || cond.Contains("snow") || weather.ActiveTemperature < 5f)
                {
                    isCold = true;
                }
            }

            if (!isCold) return;

            _breathTimer += dt;
            float interval = 60f / Mathf.Max(heartRate, 60f);
            if (_breathTimer >= interval)
            {
                _breathTimer = 0f;
                TriggerColdBreathPuff();
            }
        }

        private void TriggerColdBreathPuff()
        {
            Transform mouthOrigin = null;
            if (_animationRig != null && _animationRig.head != null)
            {
                mouthOrigin = _animationRig.head;
            }

            Vector3 emitPos = mouthOrigin != null 
                ? mouthOrigin.position + mouthOrigin.forward * 0.15f + mouthOrigin.up * -0.05f 
                : transform.position + Vector3.up * 1.65f + transform.forward * 0.2f;

            Vector3 emitDir = mouthOrigin != null ? mouthOrigin.forward : transform.forward;

            var pGo = new GameObject("BreathPuff");
            pGo.transform.position = emitPos;
            pGo.transform.rotation = Quaternion.LookRotation(emitDir);

            var ps = pGo.AddComponent<ParticleSystem>();
            var r = pGo.GetComponent<ParticleSystemRenderer>();
            r.sharedMaterial = GetParticleMaterial();

            var main = ps.main;
            main.duration = 0.8f;
            main.loop = false;
            main.startSize = 0.04f;
            main.startSpeed = 1.2f;
            main.startLifetime = 0.6f;
            main.gravityModifier = -0.1f;
            main.startColor = new Color(0.92f, 0.94f, 0.96f, 0.25f);

            var emission = ps.emission;
            emission.enabled = true;
            emission.SetBursts(new ParticleSystem.Burst[] { new ParticleSystem.Burst(0f, 6) });

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Cone;
            shape.angle = 12f;
            shape.radius = 0.05f;

            var sizeOverLifetime = ps.sizeOverLifetime;
            sizeOverLifetime.enabled = true;
            AnimationCurve curve = new AnimationCurve();
            curve.AddKey(0f, 1.0f);
            curve.AddKey(1f, 3.8f);
            sizeOverLifetime.size = new ParticleSystem.MinMaxCurve(1f, curve);

            var colorOverLifetime = ps.colorOverLifetime;
            colorOverLifetime.enabled = true;
            Gradient gradient = new Gradient();
            gradient.SetKeys(
                new GradientColorKey[] { new GradientColorKey(new Color(0.92f, 0.94f, 0.96f), 0f), new GradientColorKey(new Color(0.92f, 0.94f, 0.96f), 1f) },
                new GradientAlphaKey[] { new GradientAlphaKey(0.25f, 0f), new GradientAlphaKey(0.08f, 0.4f), new GradientAlphaKey(0f, 1f) }
            );
            colorOverLifetime.color = gradient;

            ps.Play();
            Destroy(pGo, 1.0f);
        }

        private static Material GetParticleMaterial()
        {
            if (_particleMat == null)
            {
                _particleMat = new Material(Shader.Find("Sprites/Default"));
            }
            return _particleMat;
        }
    }
}
