using System;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.Cinematics
{
    /// <summary>
    /// Master Broadcast TV Multi-Angle Split-Screen Replay Director.
    /// Manages 3-way simultaneous synchronized camera viewports
    /// (Side Rail Dolly + Aerial Sky Cam + Frontal Slit-Scan Finish).
    /// </summary>
    public class BroadcastSplitScreenDirector : MonoBehaviour
    {
        [Header("Split-Screen UI Viewports")]
        public GameObject splitScreenUIRoot;
        public RawImage camera1SideView;
        public RawImage camera2OverheadView;
        public RawImage camera3FrontalView;

        [Header("Camera Render Textures")]
        public RenderTexture sideViewRT;
        public RenderTexture overheadViewRT;
        public RenderTexture frontalViewRT;

        public void EnableSplitScreenReplay(bool enable)
        {
            if (splitScreenUIRoot != null)
            {
                splitScreenUIRoot.SetActive(enable);
            }
        }
    }
}
