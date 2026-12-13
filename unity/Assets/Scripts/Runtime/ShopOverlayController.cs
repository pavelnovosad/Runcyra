using UnityEngine;
using RunCyra.Career;

public class ShopOverlayController : MonoBehaviour
{
    public WorldOverlayController overlay;
    public HoloShoeShowroom showroom;

    private void Start()
    {
        if (overlay != null)
        {
            overlay.Configure(
                "shop",
                "Runner 3D Showroom & Equipment Store",
                "Explore & buy 3D avatars, race kits, specialized spikes, compression gear, and discipline-targeted equipment. Inspect items in 3D interactive holographic display with live stat bonus feedback!"
            );
        }

        if (showroom == null)
        {
            showroom = FindAnyObjectByType<HoloShoeShowroom>();
        }
    }

    /// <summary>
    /// Updates the 3D holographic showroom preview when an item is tapped in the shop overlay.
    /// </summary>
    public void SelectShopItem(EquipmentStatService.EquipmentItem item)
    {
        if (item == null) return;
        if (showroom != null)
        {
            showroom.SetShowroomRarity(item.rarity);
        }
    }
}
