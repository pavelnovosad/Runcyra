using UnityEngine;
using UnityEngine.EventSystems;

[RequireComponent(typeof(Collider))]
public class WorldBuildingInteractable : MonoBehaviour
{
    [Tooltip("stadium, lab, shop, or museum")]
    public string zoneId = "stadium";

    [Tooltip("Friendly label for UI overlays")]
    public string displayName = "Building";

    [Tooltip("Optional marker point for floating action bubble")]
    public Transform bubbleAnchor;

    [Tooltip("Open this destination immediately when tapped.")]
    public bool openImmediately = true;

    private FlutterUnityBridge _bridge;

    private void Awake()
    {
        _bridge = FindAnyObjectByType<FlutterUnityBridge>();
    }

    private void OnMouseDown()
    {
        if (IsPointerOverUi())
        {
            return;
        }

        Select();
        if (openImmediately)
        {
            Open();
        }
    }

    public void Select()
    {
        var controller = MainMapSceneController.Instance;
        if (controller != null)
        {
            controller.OnZoneSelected(zoneId);
        }

        var bridge = _bridge != null ? _bridge : FindAnyObjectByType<FlutterUnityBridge>();
        if (bridge != null && controller == null)
        {
            bridge.SelectZone(zoneId);
        }

        if (WorldSelectionBubble.Instance != null)
        {
            WorldSelectionBubble.Instance.Show(
                bubbleAnchor != null ? bubbleAnchor : transform,
                zoneId,
                displayName
            );
        }
    }

    public void Open()
    {
        var controller = MainMapSceneController.Instance;
        if (controller != null)
        {
            controller.OpenZone(zoneId);
            return;
        }

        var bridge = _bridge != null ? _bridge : FindAnyObjectByType<FlutterUnityBridge>();
        bridge?.RequestZoneOpen(zoneId);
    }

    public Vector3 BubbleWorldPosition()
    {
        if (bubbleAnchor != null)
        {
            return bubbleAnchor.position;
        }

        return transform.position + new Vector3(0f, 6f, 0f);
    }

    private static bool IsPointerOverUi()
    {
        if (EventSystem.current == null)
        {
            return false;
        }

        for (var i = 0; i < Input.touchCount; i++)
        {
            var touch = Input.GetTouch(i);
            if (touch.phase != TouchPhase.Ended &&
                touch.phase != TouchPhase.Canceled &&
                EventSystem.current.IsPointerOverGameObject(touch.fingerId))
            {
                return true;
            }
        }

        return Input.mousePresent && EventSystem.current.IsPointerOverGameObject();
    }
}
