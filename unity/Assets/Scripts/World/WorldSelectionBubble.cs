using TMPro;
using UnityEngine;
using UnityEngine.UI;

public class WorldSelectionBubble : MonoBehaviour
{
    public static WorldSelectionBubble Instance { get; private set; }

    [Header("UI")]
    public RectTransform root;
    public Button actionButton;
    public TMP_Text titleText;

    [Header("Camera")]
    public Camera worldCamera;

    private Transform _target;
    private string _zoneId;
    private FlutterUnityBridge _bridge;

    private void Awake()
    {
        Instance = this;
        _bridge = FindAnyObjectByType<FlutterUnityBridge>();
        Hide();
        if (actionButton != null)
        {
            actionButton.onClick.AddListener(OnActionClicked);
        }
    }

    private void LateUpdate()
    {
        if (_target == null || root == null || worldCamera == null)
        {
            return;
        }

        var screenPoint = worldCamera.WorldToScreenPoint(_target.position);
        if (screenPoint.z <= 0f)
        {
            root.gameObject.SetActive(false);
            return;
        }

        root.position = screenPoint;
        if (!root.gameObject.activeSelf)
        {
            root.gameObject.SetActive(true);
        }
    }

    public void Show(Transform target, string zoneId, string title)
    {
        _target = target;
        _zoneId = zoneId;
        if (titleText != null)
        {
            titleText.text = title;
        }
        if (root != null)
        {
            root.gameObject.SetActive(true);
        }
    }

    public void Hide()
    {
        _target = null;
        _zoneId = string.Empty;
        if (root != null)
        {
            root.gameObject.SetActive(false);
        }
    }

    private void OnActionClicked()
    {
        if (_bridge == null)
        {
            _bridge = FindAnyObjectByType<FlutterUnityBridge>();
        }

        if (_bridge != null && !string.IsNullOrEmpty(_zoneId))
        {
            _bridge.RequestZoneOpen(_zoneId);
        }
    }
}
