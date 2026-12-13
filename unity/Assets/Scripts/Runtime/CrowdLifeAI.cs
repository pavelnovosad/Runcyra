using System.Collections;
using UnityEngine;
using RunCyra.Audio;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Crowd Life Spectators & Stadium Echo Slapback Acoustics Solver.
    /// Operates dynamic crowd AI reactions based on race situations (finishes, PBs, home lead).
    /// Simulates 3D acoustic reflections by scheduling delayed starting-pistol echo bounds off the stadium concrete stands.
    /// </summary>
    public class CrowdLifeAI : MonoBehaviour
    {
        public static CrowdLifeAI Instance { get; private set; }

        [Header("Acoustic Slapback Settings")]
        public AudioSource echoSource;
        public float standEchoDelay1 = 0.18f; // Delay for 1st reflection off nearest stand
        public float standEchoDelay2 = 0.34f; // Delay for 2nd reflection off opposite stand
        [Range(0f, 1f)] public float echoDecay = 0.55f;

        [Header("AI Spectator Tension")]
        public bool standsStandingOnCloseFinish = true;
        [Range(0.7f, 1.0f)] public float finishZoneTriggerDistance01 = 0.85f;

        // ── Private Cache ────────────────────────────────────────────────────────
        private StadiumRaceController _raceController;
        private CrowdSimulator _crowdSim;
        private CrowdAtmosphereController _atmosphere;
        private bool _hasTriggeredFinishOvation = false;
        private bool _hasFiredGunEcho = false;

        private void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        private void Start()
        {
            _raceController = StadiumRaceController.Instance;
            _crowdSim = CrowdSimulator.Instance;
            _atmosphere = CrowdAtmosphereController.Instance;

            if (echoSource == null)
            {
                echoSource = gameObject.AddComponent<AudioSource>();
                echoSource.spatialBlend = 1.0f; // full 3D spatial
                echoSource.playOnAwake = false;
            }
        }

        private void Update()
        {
            if (_raceController == null) _raceController = StadiumRaceController.Instance;
            if (_crowdSim == null) _crowdSim = CrowdSimulator.Instance;
            if (_atmosphere == null) _atmosphere = CrowdAtmosphereController.Instance;

            if (_raceController == null || _crowdSim == null) return;

            // 1. Monitor runner progress for dynamic TV standing ovation zones
            float progress = _raceController.ProceduralAnimation != null 
                ? GetPlayerProgress()
                : 0f;

            if (progress >= finishZoneTriggerDistance01 && !_hasTriggeredFinishOvation)
            {
                TriggerFinishOvationSequence();
            }
        }

        private float GetPlayerProgress()
        {
            // Simple robust progress calculation based on active player distance run
            if (_raceController == null) return 0f;
            
            // Re-use current progress calculation or read it safely
            // We can approximate based on elapsed time or position relative to standard 100m track length
            Vector3 pos = _raceController.ProceduralAnimation.transform.position;
            float zPos = Mathf.Clamp(pos.z, 0f, 100f);
            return zPos / 100f;
        }

        private void TriggerFinishOvationSequence()
        {
            _hasTriggeredFinishOvation = true;

            // Crowd jumps up to stand near the finish line (first sectors)
            if (_crowdSim != null)
            {
                _crowdSim.SetCheerState(CrowdSimulator.CheerLevel.Ovation);
                _crowdSim.StartZoneChant(0f, 85f); // Front-row home sector starts intense finish chant
            }

            // Rapid camera flashes in the stands to mimic 80,000 spectators taking photos during the final sprint
            if (_atmosphere != null)
            {
                _atmosphere.TriggerFlashBurst(180);
            }
        }

        /// <summary>
        /// Called when the starter pistol fires to schedule realistic physical echo reflections.
        /// </summary>
        public void TriggerStarterPistolSlapback(AudioClip gunClip)
        {
            if (_hasFiredGunEcho || gunClip == null) return;
            _hasFiredGunEcho = true;

            // Play primary dry shot (instantly)
            if (echoSource != null)
            {
                echoSource.clip = gunClip;
                echoSource.volume = 0.9f;
                echoSource.Play();
            }

            // Schedule delayed structural reflections (slapbacks off stands)
            StartCoroutine(PlayReflectionEcho(gunClip, standEchoDelay1, echoDecay));
            StartCoroutine(PlayReflectionEcho(gunClip, standEchoDelay2, echoDecay * echoDecay));
        }

        private IEnumerator PlayReflectionEcho(AudioClip clip, float delay, float volumeMult)
        {
            yield return new WaitForSeconds(delay);

            if (echoSource != null && clip != null)
            {
                // Instantiate a temporary physical slapback source positioned at a stand reflection coordinate
                var tempEchoObj = new GameObject("Pistol_Echo_Reflector");
                
                // Position reflection at stands (e.g. 50 meters out)
                tempEchoObj.transform.position = new Vector3(Random.Range(-45f, 45f), 12f, 60f);

                var tempSource = tempEchoObj.AddComponent<AudioSource>();
                tempSource.clip = clip;
                tempSource.spatialBlend = 1.0f;
                tempSource.volume = 0.45f * volumeMult;
                
                // Lowpass filter to simulate atmospheric high-frequency absorption over distance
                var lowpass = tempEchoObj.AddComponent<AudioLowPassFilter>();
                lowpass.cutoffFrequency = Mathf.Lerp(1200f, 2200f, volumeMult);

                tempSource.Play();

                Destroy(tempEchoObj, clip.length + 0.5f);
            }
        }

        /// <summary>
        /// Triggers a synchronised stadium Mexican Wave (e.g., during celebration victory lap).
        /// </summary>
        public void TriggerVictoryCelebration()
        {
            if (_crowdSim != null)
            {
                _crowdSim.SetCheerState(CrowdSimulator.CheerLevel.Ovation);
                _crowdSim.TriggerMexicanWave(180f, 95f);
            }
            if (_atmosphere != null)
            {
                _atmosphere.TriggerFlashBurst(250);
            }
        }

        /// <summary>
        /// Reset state machine for next race.
        /// </summary>
        public void ResetState()
        {
            _hasTriggeredFinishOvation = false;
            _hasFiredGunEcho = false;
        }
    }
}
