using TMPro;
using UnityEngine;
using UnityEngine.UI;

/// <summary>
/// In-game scoreboard panel for a decathlon/heptathlon. Builds itself procedurally via
/// <see cref="RuntimeUiFactory"/> (consistent with the rest of the HUD) and renders the live
/// standings/points from <see cref="CombinedEventScoreboardFormatter"/>. Call <see cref="Build"/>
/// once under a Canvas, then <see cref="Render"/> after each event submission.
/// </summary>
public class CombinedEventScoreboardUI : MonoBehaviour
{
    private Image _panel;
    private TextMeshProUGUI _title;
    private TextMeshProUGUI _body;
    private TextMeshProUGUI _footer;
    private bool _built;

    public bool IsBuilt => _built;

    /// <summary>Builds the panel under <paramref name="canvasParent"/> (idempotent).</summary>
    public void Build(Transform canvasParent)
    {
        if (_built)
        {
            return;
        }

        _panel = RuntimeUiFactory.CreatePanel(canvasParent, "CombinedEventScoreboard",
            new Color(0.05f, 0.06f, 0.09f, 0.85f));
        var prect = _panel.rectTransform;
        prect.anchorMin = new Vector2(1f, 1f);
        prect.anchorMax = new Vector2(1f, 1f);
        prect.pivot = new Vector2(1f, 1f);
        prect.anchoredPosition = new Vector2(-24f, -24f);
        prect.sizeDelta = new Vector2(560f, 460f);

        _title = RuntimeUiFactory.CreateText(prect, "Title", string.Empty, 26, TextAnchor.UpperLeft);
        var trect = _title.rectTransform;
        trect.anchorMin = new Vector2(0f, 1f);
        trect.anchorMax = new Vector2(1f, 1f);
        trect.pivot = new Vector2(0.5f, 1f);
        trect.sizeDelta = new Vector2(-40f, 44f);
        trect.anchoredPosition = new Vector2(0f, -16f);

        _body = RuntimeUiFactory.CreateText(prect, "Standings", string.Empty, 20, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(_body.rectTransform, 20f, 20f, 64f, 48f);

        _footer = RuntimeUiFactory.CreateText(prect, "Footer", string.Empty, 18, TextAnchor.LowerLeft);
        var frect = _footer.rectTransform;
        frect.anchorMin = new Vector2(0f, 0f);
        frect.anchorMax = new Vector2(1f, 0f);
        frect.pivot = new Vector2(0.5f, 0f);
        frect.sizeDelta = new Vector2(-40f, 32f);
        frect.anchoredPosition = new Vector2(0f, 12f);

        _built = true;
    }

    /// <summary>Refreshes the scoreboard for the current state; hides itself when no event is active.</summary>
    public void Render(WorldGameState state, string playerName)
    {
        if (!_built)
        {
            return;
        }

        bool active = CombinedEventOrchestrator.IsActive(state);
        if (_panel != null)
        {
            _panel.gameObject.SetActive(active);
        }
        if (!active)
        {
            return;
        }

        _title.text = CombinedEventScoreboardFormatter.FormatTitle(state);
        _body.text = CombinedEventScoreboardFormatter.FormatStandings(state, playerName);
        _footer.text = CombinedEventScoreboardFormatter.FormatFooter(state, playerName);
    }

    public void SetVisible(bool visible)
    {
        if (_panel != null)
        {
            _panel.gameObject.SetActive(visible);
        }
    }
}
