using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

public partial class StadiumRaceController
{
    [Header("Stadium Trophy Room State")]
    private Button _hudTrophyRoomButton;
    private GameObject _trophyRoomOverlayRoot;
    private TMP_Text _trophyRoomHeaderStatusText;
    private Button _trophyRoomBackButton;

    /// <summary>
    /// Initializes and builds the Trophy Showcase Room button and overlay in the main race HUD canvas.
    /// </summary>
    private void BuildTrophyRoomUI(Transform parent)
    {
        // 1. Add HUD trigger button (floating trophy button stacked below Photo mode)
        var trophyBtn = CreateButton(parent, "TrophyRoomTriggerButton", "🏆 Trofeje", new Color(0.14f, 0.12f, 0.22f, 0.92f));
        var trophyRect = trophyBtn.GetComponent<RectTransform>();
        trophyRect.anchorMin = new Vector2(0.87f, 0.59f);
        trophyRect.anchorMax = new Vector2(0.96f, 0.65f);
        trophyRect.offsetMin = Vector2.zero;
        trophyRect.offsetMax = Vector2.zero;
        trophyBtn.onClick.AddListener(ToggleTrophyRoom);
        _hudTrophyRoomButton = trophyBtn;

        // 2. Build Trophy Room HUD Overlay
        BuildTrophyRoomOverlay(parent);
    }

    /// <summary>
    /// Builds the top/bottom HUD overlay shown when inspecting the 3D trophy room.
    /// </summary>
    private void BuildTrophyRoomOverlay(Transform parent)
    {
        var overlayGo = new GameObject("TrophyRoomOverlayRoot");
        overlayGo.transform.SetParent(parent, false);
        var overlayRect = overlayGo.AddComponent<RectTransform>();
        overlayRect.anchorMin = Vector2.zero;
        overlayRect.anchorMax = Vector2.one;
        overlayRect.offsetMin = Vector2.zero;
        overlayRect.offsetMax = Vector2.zero;

        // Header Banner
        var headerGo = CreatePanel(overlayGo.transform, "TrophyHeaderPanel", new Color(0.04f, 0.06f, 0.10f, 0.88f));
        var headerRect = headerGo.GetComponent<RectTransform>();
        headerRect.anchorMin = new Vector2(0.20f, 0.90f);
        headerRect.anchorMax = new Vector2(0.80f, 0.98f);
        headerRect.offsetMin = Vector2.zero;
        headerRect.offsetMax = Vector2.zero;

        _trophyRoomHeaderStatusText = CreateText(headerGo.transform, "TrophyHeaderText", "🏆 OLYMPIJSKÁ SÍŇ SLÁVY & TROFEJE", 24, TextAnchor.MiddleCenter);
        Stretch(_trophyRoomHeaderStatusText.rectTransform, 10f, 10f, 6f, 6f);
        _trophyRoomHeaderStatusText.color = new Color(1.0f, 0.88f, 0.35f);

        // Close / Return Button
        var backBtn = CreateButton(overlayGo.transform, "TrophyBackButton", "← Zpět na stadion", new Color(0.18f, 0.20f, 0.28f, 0.95f));
        var backRect = backBtn.GetComponent<RectTransform>();
        backRect.anchorMin = new Vector2(0.03f, 0.90f);
        backRect.anchorMax = new Vector2(0.18f, 0.97f);
        backRect.offsetMin = Vector2.zero;
        backRect.offsetMax = Vector2.zero;
        backBtn.onClick.AddListener(CloseTrophyRoom);
        _trophyRoomBackButton = backBtn;

        _trophyRoomOverlayRoot = overlayGo;
        _trophyRoomOverlayRoot.SetActive(false);
    }

    /// <summary>
    /// Toggles the 3D Trophy Showcase Room.
    /// </summary>
    public void ToggleTrophyRoom()
    {
        if (TrophyRoomManager.Instance != null && TrophyRoomManager.Instance.IsRoomActive)
        {
            CloseTrophyRoom();
        }
        else
        {
            OpenTrophyRoom();
        }
    }

    /// <summary>
    /// Opens the 3D Trophy Showcase Room and activates showcase camera mode.
    /// </summary>
    public void OpenTrophyRoom()
    {
        TrophyRoomManager.EnsureInstalled();
        if (TrophyRoomManager.Instance == null) return;

        // Sync achievements from player world state
        if (_state != null)
        {
            TrophyRoomManager.Instance.SyncFromState(_state);
        }

        // Hide race panels
        SetRacePanelsVisible(false);

        // Enter showcase room with main race camera
        TrophyRoomManager.Instance.EnterTrophyRoom(_raceCamera);

        if (_trophyRoomOverlayRoot != null)
        {
            _trophyRoomOverlayRoot.SetActive(true);
            if (_trophyRoomHeaderStatusText != null)
            {
                int count = TrophyRoomManager.Instance.TotalTrophiesCount;
                _trophyRoomHeaderStatusText.text = $"🏆 OLYMPIJSKÁ SÍŇ SLÁVY ({count} Odemčených trofejí)";
            }
        }
    }

    /// <summary>
    /// Closes the 3D Trophy Showcase Room and restores race stadium view.
    /// </summary>
    public void CloseTrophyRoom()
    {
        if (TrophyRoomManager.Instance != null)
        {
            TrophyRoomManager.Instance.ExitTrophyRoom();
        }

        if (_trophyRoomOverlayRoot != null)
        {
            _trophyRoomOverlayRoot.SetActive(false);
        }

        // Restore race panels
        SetRacePanelsVisible(true);
    }

    /// <summary>
    /// Helper to hide/restore HUD panels when transitioning to/from Trophy Room.
    /// </summary>
    private void SetRacePanelsVisible(bool visible)
    {
        if (_eventText != null) _eventText.transform.parent.gameObject.SetActive(visible);
        if (_timerText != null) _timerText.transform.parent.gameObject.SetActive(visible);
        if (_pauseButton != null) _pauseButton.gameObject.SetActive(visible);
        if (_hudPhotoButton != null) _hudPhotoButton.gameObject.SetActive(visible);
        if (_hudTrophyRoomButton != null) _hudTrophyRoomButton.gameObject.SetActive(visible);
    }
}
