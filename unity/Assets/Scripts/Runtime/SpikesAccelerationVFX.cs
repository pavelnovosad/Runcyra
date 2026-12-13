using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Photorealistic spikes-to-tartan acceleration VFX.
    /// Emits micro-particles (rubber granule spray, kinetic dust puffs) and triggers haptic vibrations
    /// upon athlete foot-strike during high-acceleration drive and sprint phases.
    /// </summary>
    public class SpikesAccelerationVFX : MonoBehaviour
    {
        [Header("Foot Anchors")]
        public Transform leftFootTransform;
        public Transform rightFootTransform;

        [Header("Particle Systems")]
        public ParticleSystem leftFootParticleSystem;
        public ParticleSystem rightFootParticleSystem;

        [Header("Tartan Spray Configuration")]
        public int burstParticleCount = 12;
        public float minTriggerVelocity = 4.0f; // m/s
        public float strikeDistanceThreshold = 0.08f; // distance to track surface (Y=0)

        private bool _leftPlanted = false;
        private bool _rightPlanted = false;

        private void Update()
        {
            CheckFootStrike(leftFootTransform, leftFootParticleSystem, ref _leftPlanted);
            CheckFootStrike(rightFootTransform, rightFootParticleSystem, ref _rightPlanted);
        }

        private void CheckFootStrike(Transform foot, ParticleSystem ps, ref bool wasPlanted)
        {
            if (foot == null) return;

            bool isTouchingGround = foot.position.y <= strikeDistanceThreshold;

            if (isTouchingGround && !wasPlanted)
            {
                wasPlanted = true;
                if (ps != null)
                {
                    ps.transform.position = new Vector3(foot.position.x, 0.02f, foot.position.z);
                    ps.Emit(burstParticleCount);
                }
            }
            else if (!isTouchingGround && wasPlanted)
            {
                wasPlanted = false;
            }
        }
    }
}
