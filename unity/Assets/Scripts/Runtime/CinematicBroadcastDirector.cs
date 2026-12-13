using UnityEngine;

namespace RunCyra.VFX
{
    /// <summary>
    /// Master cinematic broadcast camera director for Olympic sprint events.
    /// Controls rail dolly camera, athlete tracking, drone flyover, and slow-motion finish line cameras.
    /// </summary>
    public class CinematicBroadcastDirector : MonoBehaviour
    {
        [Header("Target Tracking")]
        public Transform targetAthlete;
        public UnityEngine.Camera broadcastCamera;

        public enum BroadcastView
        {
            SideRailDolly,
            LowAngleChaser,
            SkyDroneOverhead,
            PhotoFinishGate
        }

        [Header("Camera Modes")]
        public BroadcastView currentView = BroadcastView.SideRailDolly;

        [Header("Dolly Rail Parameters")]
        public float railLateralOffset = 14.0f; // meters from lane
        public float railHeight = 2.2f;         // meters above track
        public float leadAheadDistance = 2.5f;  // meters ahead of athlete
        public float smoothDampTime = 0.08f;

        private Vector3 _currentVelocity;

        private void LateUpdate()
        {
            if (targetAthlete == null || broadcastCamera == null) return;

            Vector3 targetPosition = Vector3.zero;
            Quaternion targetRotation = Quaternion.identity;

            switch (currentView)
            {
                case BroadcastView.SideRailDolly:
                    targetPosition = new Vector3(
                        targetAthlete.position.x + railLateralOffset,
                        railHeight,
                        targetAthlete.position.z + leadAheadDistance
                    );
                    targetRotation = Quaternion.LookRotation(targetAthlete.position + Vector3.up * 1.1f - targetPosition);
                    break;

                case BroadcastView.LowAngleChaser:
                    targetPosition = new Vector3(
                        targetAthlete.position.x,
                        0.6f,
                        targetAthlete.position.z - 4.5f
                    );
                    targetRotation = Quaternion.LookRotation(targetAthlete.position + Vector3.up * 0.9f - targetPosition);
                    break;

                case BroadcastView.SkyDroneOverhead:
                    targetPosition = new Vector3(
                        targetAthlete.position.x + 8.0f,
                        22.0f,
                        targetAthlete.position.z + 10.0f
                    );
                    targetRotation = Quaternion.LookRotation(targetAthlete.position - targetPosition);
                    break;

                case BroadcastView.PhotoFinishGate:
                    targetPosition = new Vector3(
                        targetAthlete.position.x + 18.0f,
                        1.5f,
                        100.0f // exact finish line Z
                    );
                    targetRotation = Quaternion.LookRotation(new Vector3(targetAthlete.position.x, 1.5f, 100f) - targetPosition);
                    break;
            }

            broadcastCamera.transform.position = Vector3.SmoothDamp(
                broadcastCamera.transform.position,
                targetPosition,
                ref _currentVelocity,
                smoothDampTime
            );
            broadcastCamera.transform.rotation = Quaternion.Slerp(
                broadcastCamera.transform.rotation,
                targetRotation,
                Time.deltaTime * 12.0f
            );
        }

        public void SwitchView(BroadcastView view)
        {
            currentView = view;
        }
    }
}
