using System;
using UnityEngine;

namespace RunCyra.Stadium
{
    public enum BroadcastCameraAngle
    {
        StartLineDollyCloseUp, // Startovní bloky, detaily obličeje a dýchání
        OverheadSpidercamDive, // Letecká Spidercam klesající k dráze při výstřelu
        HighSpeedTracksideRail,// Boční kolejová kamera jedoucí 45 km/h vedle běžců
        PhotoFinishSlitScan,   // Cílová kamera z boku pro milimetrový dojezd
        VictoryPodiumOrbit     // Orbitální oslavná kamera kolem stupňů vítězů
    }

    /// <summary>
    /// Master AAAA Cinematic Olympic TV Broadcast Camera Director.
    /// Manages 4K gyro-stabilized Spidercam, motorized trackside rail dolly,
    /// photo-finish slit-scan split screens, and dramatic slow-motion replay cuts.
    /// </summary>
    public class CinematicOlympicBroadcastDirector : MonoBehaviour
    {
        public static CinematicOlympicBroadcastDirector Instance { get; private set; }

        [Header("Active Broadcast State")]
        public BroadcastCameraAngle currentAngle = BroadcastCameraAngle.StartLineDollyCloseUp;
        public float cameraTransitionSpeed = 4.5f;

        [Header("3D Camera Rig References")]
        public Transform mainBroadcastCamera;
        public Transform spidercamPodTransform;
        public Transform tracksideRailDollyTransform;
        public Transform athleteTargetToFollow;

        private float _orbitAngle = 0.0f;

        private void Awake()
        {
            if (Instance == null) Instance = this;
            if (mainBroadcastCamera == null && UnityEngine.Camera.main != null) mainBroadcastCamera = UnityEngine.Camera.main.transform;
        }

        private void LateUpdate()
        {
            if (mainBroadcastCamera == null) return;

            Vector3 targetPos = mainBroadcastCamera.position;
            Quaternion targetRot = mainBroadcastCamera.rotation;

            Vector3 athletePos = (athleteTargetToFollow != null) ? athleteTargetToFollow.position : new Vector3(-30f, 0f, -37.6f);

            switch (currentAngle)
            {
                case BroadcastCameraAngle.StartLineDollyCloseUp:
                    targetPos = athletePos + new Vector3(1.4f, 0.75f, 2.2f);
                    targetRot = Quaternion.LookRotation(athletePos + new Vector3(0, 0.9f, 0) - targetPos);
                    break;

                case BroadcastCameraAngle.OverheadSpidercamDive:
                    targetPos = athletePos + new Vector3(0f, 8.5f, -6.0f);
                    targetRot = Quaternion.LookRotation(athletePos + new Vector3(0, 0.5f, 4.0f) - targetPos);
                    if (spidercamPodTransform != null) spidercamPodTransform.position = targetPos;
                    break;

                case BroadcastCameraAngle.HighSpeedTracksideRail:
                    targetPos = new Vector3(-36.5f, 1.2f, athletePos.z);
                    targetRot = Quaternion.LookRotation(athletePos + new Vector3(0, 1.1f, 0) - targetPos);
                    if (tracksideRailDollyTransform != null) tracksideRailDollyTransform.position = targetPos;
                    break;

                case BroadcastCameraAngle.PhotoFinishSlitScan:
                    targetPos = new Vector3(-28.0f, 1.35f, 42.0f);
                    targetRot = Quaternion.Euler(0f, -90f, 0f);
                    break;

                case BroadcastCameraAngle.VictoryPodiumOrbit:
                    _orbitAngle += Time.deltaTime * 35.0f;
                    float rad = _orbitAngle * Mathf.Deg2Rad;
                    Vector3 podiumCenter = new Vector3(0f, 0.5f, 25f);
                    targetPos = podiumCenter + new Vector3(Mathf.Cos(rad) * 6.5f, 2.2f, Mathf.Sin(rad) * 6.5f);
                    targetRot = Quaternion.LookRotation(podiumCenter + new Vector3(0, 1.2f, 0) - targetPos);
                    break;
            }

            mainBroadcastCamera.position = Vector3.Lerp(mainBroadcastCamera.position, targetPos, Time.deltaTime * cameraTransitionSpeed);
            mainBroadcastCamera.rotation = Quaternion.Slerp(mainBroadcastCamera.rotation, targetRot, Time.deltaTime * cameraTransitionSpeed);
        }

        public void SwitchBroadcastAngle(BroadcastCameraAngle newAngle)
        {
            currentAngle = newAngle;
            Debug.Log($"[BroadcastDirector] 🎥 Změna televizního úhlu: {newAngle}");
        }
    }
}
