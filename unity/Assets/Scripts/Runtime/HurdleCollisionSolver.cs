using UnityEngine;
using System.Collections;
using System.Collections.Generic;

namespace RunCyra.Track
{
    /// <summary>
    /// Monitors athlete crossings and triggers realistic hurdle knockdown physics,
    /// type-specific particle explosions (sparks, steam, glitter), and collision audio cues.
    /// </summary>
    public class HurdleCollisionSolver : MonoBehaviour
    {
        [Header("Settings")]
        public float hurdleHeight = 1.0f;
        public float laneWidth = 1.2f;

        private bool _isKnockedDown = false;
        private string _hurdleType = "Standard";
        private float _zCoord;

        // Visual properties based on model name
        private Color _particleColor = new Color(0.8f, 0.5f, 0.2f, 1f); // Wood/splinters
        private int _particleCount = 25;

        private void Start()
        {
            _zCoord = transform.position.z;
            DetectHurdleType();
        }

        private void DetectHurdleType()
        {
            string nameLower = gameObject.name.ToLowerInvariant();
            Transform child = transform.Find("CustomHurdleModel");
            if (child != null)
            {
                // Inspect children or model name
                string meshName = child.gameObject.name.ToLowerInvariant();
                if (meshName.Contains("neon") || nameLower.Contains("neon"))
                {
                    _hurdleType = "Neon";
                    _particleColor = new Color(0f, 0.95f, 1f, 1f); // Electric cyan sparks
                    _particleCount = 40;
                }
                else if (meshName.Contains("steam") || nameLower.Contains("steam"))
                {
                    _hurdleType = "Steam";
                    _particleColor = new Color(0.9f, 0.9f, 0.95f, 0.8f); // Translucent steam puffs
                    _particleCount = 35;
                }
                else if (meshName.Contains("gold") || nameLower.Contains("gold"))
                {
                    _hurdleType = "Gold";
                    _particleColor = new Color(1f, 0.85f, 0f, 1f); // Golden glitter
                    _particleCount = 50;
                }
                else if (meshName.Contains("dragon") || nameLower.Contains("dragon"))
                {
                    _hurdleType = "Dragon";
                    _particleColor = new Color(1f, 0.2f, 0f, 1f); // Crimson fire sparks
                    _particleCount = 45;
                }
                else if (meshName.Contains("valkyrie") || nameLower.Contains("valkyrie"))
                {
                    _hurdleType = "Valkyrie";
                    _particleColor = new Color(0.9f, 0.9f, 1f, 1f); // Bright white/silver light
                    _particleCount = 45;
                }
                else if (meshName.Contains("solar") || nameLower.Contains("solar"))
                {
                    _hurdleType = "Solar";
                    _particleColor = new Color(1f, 0.5f, 0f, 1f); // Sun flare orange
                    _particleCount = 50;
                }
                else if (meshName.Contains("void") || nameLower.Contains("void"))
                {
                    _hurdleType = "Void";
                    _particleColor = new Color(0.5f, 0f, 1f, 1f); // Void purple energy
                    _particleCount = 40;
                }
                else if (meshName.Contains("emerald") || nameLower.Contains("emerald"))
                {
                    _hurdleType = "Emerald";
                    _particleColor = new Color(0f, 1f, 0.4f, 1f); // Emerald green glint
                    _particleCount = 45;
                }
            }
        }

        private void Update()
        {
            if (_isKnockedDown) return;

            // Find all active athletes in the scene
            var athletes = Object.FindObjectsByType<RunCyra.Athlete.AthleteProceduralAnimation>();
            foreach (var athlete in athletes)
            {
                Vector3 athletePos = athlete.transform.position;
                
                // Since the athlete runs in the positive Z direction:
                // Check if athlete has just crossed the hurdle Z plane
                float zDistance = athletePos.z - _zCoord;

                // Thresholds: within the lane width (X) and crossing hurdle Z within a tiny frame
                if (zDistance > -0.05f && zDistance < 0.35f && Mathf.Abs(athletePos.x - transform.position.x) < (laneWidth * 0.5f))
                {
                    // Check if they clip the hurdle:
                    // If athlete Y is low (feet are near ground and they failed to jump/clear it high enough)
                    // Or if they are highly fatigued (fatigue > 0.65f), add a small random chance of failure for visual realism.
                    float fatigue = athlete.fatigue;
                    bool isPlayer = athlete.gameObject.name.ToLowerInvariant().Contains("hero") || athlete.gameObject.name.ToLowerInvariant().Contains("runner");
                    
                    float clipProbability = isPlayer ? 0.05f : 0.12f;
                    if (fatigue > 0.65f) clipProbability += 0.15f;

                    // If Y coordinate is low, or if the probability rolls true:
                    if (athletePos.y < 0.25f || Random.value < clipProbability)
                    {
                        TriggerKnockdown();
                        break;
                    }
                }
            }
        }

        public void TriggerKnockdown()
        {
            if (_isKnockedDown) return;
            _isKnockedDown = true;

            // 1. Procedural tipping animation
            StartCoroutine(TipOverSequence());

            // 2. Play clash sound
            PlayClashAudio();

            // 3. Spawn visual particles
            SpawnSplinterParticles();
        }

        private IEnumerator TipOverSequence()
        {
            float duration = 0.22f;
            float elapsed = 0f;
            Quaternion startRot = transform.rotation;
            Quaternion endRot = Quaternion.Euler(85f, transform.rotation.eulerAngles.y, transform.rotation.eulerAngles.z);

            Vector3 startPos = transform.position;
            // Slide slightly forward as it tips over
            Vector3 endPos = startPos + transform.forward * 0.28f - transform.up * 0.08f;

            while (elapsed < duration)
            {
                elapsed += Time.deltaTime;
                float t = elapsed / duration;
                // Easing out bounce/elastic feeling
                float ease = 1f - Mathf.Pow(1f - t, 3); 
                transform.rotation = Quaternion.Slerp(startRot, endRot, ease);
                transform.position = Vector3.Lerp(startPos, endPos, ease);
                yield return null;
            }

            transform.rotation = endRot;
            transform.position = endPos;
        }

        private void PlayClashAudio()
        {
            var go = new GameObject("HurdleClashAudioSource");
            go.transform.position = transform.position;
            var audioSource = go.AddComponent<AudioSource>();
            audioSource.spatialBlend = 1.0f;
            audioSource.minDistance = 3f;
            audioSource.maxDistance = 25f;
            audioSource.volume = 0.8f;

            // Generate a synthetic crash sound so it's 100% self-contained and zero-asset
            audioSource.clip = CreateProceduralCrashClip();
            audioSource.Play();

            Destroy(go, 1.5f);
        }

        private AudioClip CreateProceduralCrashClip()
        {
            int sampleRate = 22050;
            float duration = 0.5f;
            int numSamples = (int)(sampleRate * duration);
            float[] samples = new float[numSamples];

            float frequency = _hurdleType switch
            {
                "Neon" => 680f,
                "Steam" => 320f,
                "Gold" => 850f,
                "Dragon" => 400f,
                "Valkyrie" => 750f,
                "Solar" => 550f,
                "Void" => 280f,
                "Emerald" => 620f,
                _ => 150f // Standard: low wooden thud
            };

            for (int i = 0; i < numSamples; i++)
            {
                float t = (float)i / sampleRate;
                float envelope = Mathf.Exp(-7f * t); // Decays quickly
                
                // Metallic resonance + white noise burst
                float noise = (Random.value * 2f - 1f) * 0.4f;
                float sine = Mathf.Sin(2f * Mathf.PI * frequency * t) * 0.6f;
                
                if (_hurdleType == "Standard")
                {
                    // More wooden/organic noise
                    samples[i] = (sine * 0.3f + noise * 0.7f) * envelope;
                }
                else
                {
                    // Metallic ringing/sparking tone
                    float ring2 = Mathf.Sin(2f * Mathf.PI * (frequency * 1.5f) * t) * 0.3f;
                    samples[i] = (sine + ring2 + noise * 0.3f) * envelope;
                }
            }

            AudioClip clip = AudioClip.Create("HurdleClashSynth", numSamples, 1, sampleRate, false);
            clip.SetData(samples, 0);
            return clip;
        }

        private void SpawnSplinterParticles()
        {
            var pGo = new GameObject("HurdleParticles");
            pGo.transform.position = transform.position + transform.up * hurdleHeight * 0.8f;
            
            var ps = pGo.AddComponent<ParticleSystem>();
            var renderer = pGo.GetComponent<ParticleSystemRenderer>();
            
            // Set simple billboard material
            renderer.sharedMaterial = GetParticleMaterial();

            var main = ps.main;
            main.duration = 1.0f;
            main.loop = false;
            main.startSize = 0.08f;
            main.startSpeed = 3.5f;
            main.startLifetime = 0.8f;
            main.gravityModifier = 1.2f;
            main.startColor = _particleColor;

            var emission = ps.emission;
            emission.enabled = true;
            emission.SetBursts(new ParticleSystem.Burst[] { new ParticleSystem.Burst(0f, _particleCount) });

            var shape = ps.shape;
            shape.shapeType = ParticleSystemShapeType.Sphere;
            shape.radius = 0.3f;

            var velOverLifetime = ps.velocityOverLifetime;
            velOverLifetime.enabled = true;
            velOverLifetime.z = new ParticleSystem.MinMaxCurve(-1.0f, 3.0f); // Blow forward in Z

            ps.Play();
            Destroy(pGo, 1.2f);
        }

        private static Material _particleMat;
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
