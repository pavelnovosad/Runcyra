using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// <summary>
/// A slim top-of-screen banner showing the current meet conditions (weather, temperature, wind)
/// from <see cref="MeetConditionsService"/>. The wind reading is tinted green when legal and amber
/// when wind-aided, so the player instantly knows whether a mark would count for records. Built
/// procedurally via <see cref="RuntimeUiFactory"/>, consistent with the rest of the HUD.
/// </summary>
public class MeetConditionsBannerUI : MonoBehaviour
{
    private static readonly Color LegalTint = new Color(0.62f, 0.90f, 0.55f, 1f);
    private static readonly Color WindAidedTint = new Color(0.98f, 0.78f, 0.30f, 1f);

    private Image _panel;
    private TextMeshProUGUI _label;
    private bool _built;

    public bool IsBuilt => _built;

    /// <summary>Builds the banner under <paramref name="canvasParent"/> (idempotent).</summary>
    public void Build(Transform canvasParent)
    {
        if (_built)
        {
            return;
        }

        _panel = RuntimeUiFactory.CreatePanel(canvasParent, "MeetConditionsBanner",
            new Color(0.04f, 0.05f, 0.08f, 0.78f));
        var prect = _panel.rectTransform;
        prect.anchorMin = new Vector2(0.5f, 1f);
        prect.anchorMax = new Vector2(0.5f, 1f);
        prect.pivot = new Vector2(0.5f, 1f);
        prect.anchoredPosition = new Vector2(0f, -16f);
        prect.sizeDelta = new Vector2(760f, 48f);

        _label = RuntimeUiFactory.CreateText(prect, "Label", string.Empty, 22, TextAnchor.MiddleCenter);
        RuntimeUiFactory.Stretch(_label.rectTransform, 16f, 16f, 4f, 4f);

        _built = true;
    }

    /// <summary>Updates the banner text/colour for the given conditions.</summary>
    public void SetConditions(MeetConditionsService.MeetConditions conditions)
    {
        if (!_built)
        {
            return;
        }
        _label.text = MeetConditionsService.Describe(conditions);
        _label.color = MeetConditionsService.IsSprintWindLegal(conditions) ? LegalTint : WindAidedTint;
    }

    public void SetVisible(bool visible)
    {
        if (_panel != null)
        {
            _panel.gameObject.SetActive(visible);
        }
    }
}
