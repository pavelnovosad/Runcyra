using UnityEngine;

public class MuseumOverlayController : MonoBehaviour
{
    public WorldOverlayController overlay;

    private void Start()
    {
        if (overlay != null)
        {
            overlay.Configure(
                "museum",
                "Records Museum",
                "Review legacy moments and inspire the fanbase. Museum visits now grant prestige and fans."
            );
        }
    }
}
