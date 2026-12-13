using System;
using System.IO;
using UnityEngine;

/// <summary>
/// Photographic filters aligned with the Cyber-Athletics Luxury aesthetic palette.
/// </summary>
public enum PhotoFilterType
{
    Natural = 0,         // Pure Olympic broadcast realism
    CyberWarm = 1,       // Golden Hour / Sunset Amber / Luxury Gold glow
    CyberFrost = 2,      // Stadium Floodlights / Cyber Azure / Cool Indigo
    MonochromeNoir = 3,  // High-Contrast Studio / Black & White Editorial
    ObsidianGold = 4     // Cyber-Athletics signature duo-tone (obsidian shadows, luxury gold highlights)
}

/// <summary>
/// Aspect ratio & resolution templates aligned with SOCIAL_SHARE_KIT.
/// </summary>
public enum SocialShareTemplate
{
    Square1x1 = 0,       // 1080x1080 (Instagram / Twitter Feed)
    Story9x16 = 1,       // 1080x1920 (Instagram / TikTok / YouTube Shorts)
    Banner16x9 = 2,      // 1920x1080 (Landscape Hero / YouTube / Web)
    Landscape4x3 = 3     // 1440x1080 (Classic Editorial Print)
}

/// <summary>
/// Payload dispatched to Flutter via FlutterUnityBridge upon photo capture.
/// </summary>
[Serializable]
public class PhotoSharePayload
{
    public string type = "social_share_photo";
    public string filePath;
    public string templateKey;
    public string filterName;
    public int width;
    public int height;
    public string discipline;
    public string athleteName;
    public string shareText;
    public long fileSizeBytes;
    public string timestamp;
}

/// <summary>
/// High-end 3D Stadium Photo Mode Controller.
/// 
/// Provides:
/// 1. Free orbit camera (yaw, pitch, distance/zoom, pan offset, custom FOV).
/// 2. Simulation pause & automatic hiding of game/broadcast HUDs.
/// 3. Cyber-Athletics Luxury photographic filters (Warm, Frost, Noir, Obsidian Gold).
/// 4. High-resolution PNG capture with Social Share Kit aspect ratio templates.
/// 5. Flutter bridge integration for instant social sharing.
/// 6. Interactive HUD with controls help overlay.
/// </summary>
public sealed class PhotoModeController : MonoBehaviour
{
    public static PhotoModeController Instance { get; private set; }

    // ── Orbit Camera Parameters ────────────────────────────────────────────────
    [Header("Orbit Limits")]
    public float minPitch = -25f;
    public float maxPitch = 80f;
    public float minDistance = 1.0f;
    public float maxDistance = 25.0f;
    public float minFov = 20.0f;
    public float maxFov = 75.0f;

    [Header("Sensitivity")]
    public float orbitSpeed = 120.0f;
    public float zoomSpeed = 3.0f;
    public float panSpeed = 2.0f;

    // Current Orbit State
    public float CurrentYaw { get; set; } = 45f;
    public float CurrentPitch { get; set; } = 15f;
    public float CurrentDistance { get; set; } = 3.6f;
    public float CurrentFov { get; set; } = 44f;
    public Vector3 CurrentPanOffset { get; set; } = Vector3.zero;

    // ── Photo Mode State ───────────────────────────────────────────────────────
    public bool IsActive { get; private set; } = false;
    public PhotoFilterType CurrentFilter { get; private set; } = PhotoFilterType.Natural;
    public SocialShareTemplate CurrentTemplate { get; private set; } = SocialShareTemplate.Square1x1;

    public Transform TargetFocus { get; set; }
    public Camera TargetCamera { get; set; }

    private float _savedTimeScale = 1.0f;
    private GameObject[] _hiddenUIs;
    private Vector3 _mousePrevPos;
    private bool _isDragging = false;
    private bool _isPanning = false;

    // Last snapshot metadata
    public string LastCapturedPath { get; private set; }
    public PhotoSharePayload LastSharePayload { get; private set; }

    // Events
    public event Action<bool> OnPhotoModeToggled;
    public event Action<PhotoFilterType> OnFilterChanged;
    public event Action<SocialShareTemplate> OnTemplateChanged;
    public event Action<string> OnPhotoCaptured;

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        DontDestroyOnLoad(gameObject);
    }

    private void OnDestroy()
    {
        if (Instance == this)
        {
            if (IsActive)
            {
                ExitPhotoMode();
            }
            Instance = null;
        }
    }

    // ── Orbit Pose Solver (Pure / Deterministic) ───────────────────────────────
    /// <summary>
    /// Pure mathematical solver for orbit camera positioning and look-at orientation.
    /// </summary>
    public static void CalculateOrbitPose(
        Vector3 targetCenter,
        float yawDeg,
        float pitchDeg,
        float distance,
        Vector3 panOffset,
        out Vector3 cameraPos,
        out Quaternion cameraRot)
    {
        pitchDeg = Mathf.Clamp(pitchDeg, -25.0f, 85.0f);
        distance = Mathf.Max(0.5f, distance);

        Quaternion rot = Quaternion.Euler(pitchDeg, yawDeg, 0f);
        Vector3 focus = targetCenter + rot * panOffset;
        Vector3 offset = rot * new Vector3(0f, 0f, -distance);
        cameraPos = focus + offset;
        cameraRot = Quaternion.LookRotation(focus - cameraPos, Vector3.up);
    }

    // ── Activation & Time Freeze ───────────────────────────────────────────────
    public void TogglePhotoMode(Camera cam, Transform target, GameObject[] uisToHide = null)
    {
        if (IsActive)
        {
            ExitPhotoMode();
        }
        else
        {
            EnterPhotoMode(cam, target, uisToHide);
        }
    }

    public void EnterPhotoMode(Camera cam, Transform target, GameObject[] uisToHide = null)
    {
        if (IsActive) return;

        IsActive = true;
        TargetCamera = cam != null ? cam : Camera.main;
        TargetFocus = target;
        _hiddenUIs = uisToHide;

        // 1. Freeze simulation
        _savedTimeScale = Time.timeScale;
        Time.timeScale = 0f;

        // 2. Hide HUDs
        if (_hiddenUIs != null)
        {
            for (int i = 0; i < _hiddenUIs.Length; i++)
            {
                if (_hiddenUIs[i] != null)
                {
                    _hiddenUIs[i].SetActive(false);
                }
            }
        }

        // 3. Initialize orbit parameters based on target and current camera
        Vector3 targetCenter = TargetFocus != null ? TargetFocus.position + Vector3.up * 1.1f : Vector3.zero;
        if (TargetCamera != null)
        {
            Vector3 camToTarget = TargetCamera.transform.position - targetCenter;
            CurrentDistance = Mathf.Clamp(camToTarget.magnitude, minDistance, maxDistance);
            if (camToTarget.sqrMagnitude > 0.01f)
            {
                Quaternion initRot = Quaternion.LookRotation(-camToTarget.normalized, Vector3.up);
                Vector3 euler = initRot.eulerAngles;
                CurrentYaw = euler.y;
                CurrentPitch = Mathf.Clamp(euler.x > 180f ? euler.x - 360f : euler.x, minPitch, maxPitch);
            }
            CurrentFov = TargetCamera.fieldOfView;
        }

        CurrentPanOffset = Vector3.zero;
        ApplyCameraPoseImmediate();

        OnPhotoModeToggled?.Invoke(true);
    }

    public void ExitPhotoMode()
    {
        if (!IsActive) return;

        IsActive = false;

        // 1. Restore simulation
        Time.timeScale = _savedTimeScale;

        // 2. Restore hidden HUDs
        if (_hiddenUIs != null)
        {
            for (int i = 0; i < _hiddenUIs.Length; i++)
            {
                if (_hiddenUIs[i] != null)
                {
                    _hiddenUIs[i].SetActive(true);
                }
            }
            _hiddenUIs = null;
        }

        OnPhotoModeToggled?.Invoke(false);
    }

    // ── Input Handling & Orbit Update ──────────────────────────────────────────
    private void Update()
    {
        if (!IsActive) return;

        HandleInput();
        ApplyCameraPoseImmediate();
    }

    private void HandleInput()
    {
        float unscaledDt = Time.unscaledDeltaTime;

        // Hotkeys
        if (Input.GetKeyDown(KeyCode.Escape))
        {
            ExitPhotoMode();
            return;
        }

        if (Input.GetKeyDown(KeyCode.F))
        {
            CycleFilter();
        }

        if (Input.GetKeyDown(KeyCode.Space) || Input.GetKeyDown(KeyCode.Return))
        {
            CaptureAndShare("Athlete", "Stadium Event");
        }

        if (Input.GetKeyDown(KeyCode.R))
        {
            ResetOrbitPose();
        }

        // Mouse Drag / Touch Orbit & Pan
        if (Input.GetMouseButtonDown(0))
        {
            _isDragging = true;
            _mousePrevPos = Input.mousePosition;
        }
        else if (Input.GetMouseButtonUp(0))
        {
            _isDragging = false;
        }

        if (Input.GetMouseButtonDown(1) || Input.GetMouseButtonDown(2))
        {
            _isPanning = true;
            _mousePrevPos = Input.mousePosition;
        }
        else if (Input.GetMouseButtonUp(1) || Input.GetMouseButtonUp(2))
        {
            _isPanning = false;
        }

        if (_isDragging && Input.GetMouseButton(0))
        {
            Vector3 delta = Input.mousePosition - _mousePrevPos;
            _mousePrevPos = Input.mousePosition;

            CurrentYaw += delta.x * (orbitSpeed * 0.1f) * unscaledDt;
            CurrentPitch -= delta.y * (orbitSpeed * 0.1f) * unscaledDt;
            CurrentPitch = Mathf.Clamp(CurrentPitch, minPitch, maxPitch);
        }
        else if (_isPanning && (Input.GetMouseButton(1) || Input.GetMouseButton(2)))
        {
            Vector3 delta = Input.mousePosition - _mousePrevPos;
            _mousePrevPos = Input.mousePosition;

            float panAmountX = delta.x * (panSpeed * 0.005f);
            float panAmountY = delta.y * (panSpeed * 0.005f);
            CurrentPanOffset += new Vector3(-panAmountX, -panAmountY, 0f);
        }

        // Scroll Wheel Zoom
        float scroll = Input.GetAxis("Mouse ScrollWheel");
        if (Mathf.Abs(scroll) > 0.001f)
        {
            CurrentDistance -= scroll * zoomSpeed;
            CurrentDistance = Mathf.Clamp(CurrentDistance, minDistance, maxDistance);
        }

        // Keyboard Arrow / WASD orbit
        float h = Input.GetAxisRaw("Horizontal");
        float v = Input.GetAxisRaw("Vertical");
        if (Mathf.Abs(h) > 0.01f || Mathf.Abs(v) > 0.01f)
        {
            if (Input.GetKey(KeyCode.LeftShift) || Input.GetKey(KeyCode.RightShift))
            {
                // Pan with Shift
                CurrentPanOffset += new Vector3(h * panSpeed * unscaledDt, v * panSpeed * unscaledDt, 0f);
            }
            else
            {
                // Orbit
                CurrentYaw += h * orbitSpeed * unscaledDt;
                CurrentPitch -= v * orbitSpeed * unscaledDt;
                CurrentPitch = Mathf.Clamp(CurrentPitch, minPitch, maxPitch);
            }
        }

        // Q / E Zoom
        if (Input.GetKey(KeyCode.Q))
        {
            CurrentDistance = Mathf.Clamp(CurrentDistance - zoomSpeed * unscaledDt, minDistance, maxDistance);
        }
        if (Input.GetKey(KeyCode.E))
        {
            CurrentDistance = Mathf.Clamp(CurrentDistance + zoomSpeed * unscaledDt, minDistance, maxDistance);
        }
    }

    private void ApplyCameraPoseImmediate()
    {
        if (TargetCamera == null) return;

        Vector3 targetCenter = TargetFocus != null ? TargetFocus.position + Vector3.up * 1.1f : Vector3.zero;
        CalculateOrbitPose(
            targetCenter,
            CurrentYaw,
            CurrentPitch,
            CurrentDistance,
            CurrentPanOffset,
            out Vector3 pos,
            out Quaternion rot
        );

        TargetCamera.transform.position = pos;
        TargetCamera.transform.rotation = rot;
        TargetCamera.fieldOfView = CurrentFov;
    }

    public void ResetOrbitPose()
    {
        CurrentYaw = 45f;
        CurrentPitch = 15f;
        CurrentDistance = 3.6f;
        CurrentFov = 44f;
        CurrentPanOffset = Vector3.zero;
    }

    // ── Filter Switching ───────────────────────────────────────────────────────
    public void SetFilter(PhotoFilterType filter)
    {
        CurrentFilter = filter;
        OnFilterChanged?.Invoke(CurrentFilter);
    }

    public void CycleFilter()
    {
        int next = ((int)CurrentFilter + 1) % 5;
        SetFilter((PhotoFilterType)next);
    }

    public void SetTemplate(SocialShareTemplate template)
    {
        CurrentTemplate = template;
        OnTemplateChanged?.Invoke(CurrentTemplate);
    }

    // ── Image Processing & Filters (Pure / Deterministic) ──────────────────────
    /// <summary>
    /// Pure color transformation for a single pixel according to the chosen photo filter.
    /// </summary>
    public static Color32 ApplyFilterToPixel(Color32 pixel, PhotoFilterType filter)
    {
        if (filter == PhotoFilterType.Natural)
        {
            return pixel;
        }

        float r = pixel.r / 255.0f;
        float g = pixel.g / 255.0f;
        float b = pixel.b / 255.0f;

        // Rec. 709 Luminance
        float lum = 0.2126f * r + 0.7152f * g + 0.0722f * b;

        switch (filter)
        {
            case PhotoFilterType.CyberWarm:
                // Golden Hour / Sunset Amber: Warm boost, amber tint, rich skin tones
                r = Mathf.Clamp01(r * 1.15f + 0.02f);
                g = Mathf.Clamp01(g * 1.02f);
                b = Mathf.Clamp01(b * 0.82f - 0.01f);
                // Contrast curve
                r = Mathf.Clamp01((r - 0.5f) * 1.12f + 0.5f);
                g = Mathf.Clamp01((g - 0.5f) * 1.12f + 0.5f);
                b = Mathf.Clamp01((b - 0.5f) * 1.12f + 0.5f);
                break;

            case PhotoFilterType.CyberFrost:
                // Stadium Floodlight / Cyber Azure: Cool tint, crisp highlights, electric blue shadow
                r = Mathf.Clamp01(r * 0.85f);
                g = Mathf.Clamp01(g * 0.98f);
                b = Mathf.Clamp01(b * 1.16f + 0.03f);
                // Clarity contrast
                r = Mathf.Clamp01((r - 0.5f) * 1.15f + 0.5f);
                g = Mathf.Clamp01((g - 0.5f) * 1.15f + 0.5f);
                b = Mathf.Clamp01((b - 0.5f) * 1.15f + 0.5f);
                break;

            case PhotoFilterType.MonochromeNoir:
                // High-Contrast Studio Black & White Editorial
                float bw = (lum - 0.5f) * 1.25f + 0.5f;
                bw = Mathf.Clamp01(bw);
                r = bw;
                g = bw;
                b = bw;
                break;

            case PhotoFilterType.ObsidianGold:
                // Luxury Duo-Tone: Deep obsidian shadows with pure Olympic Gold highlights
                float t = Mathf.Clamp01(lum);
                // Shadows: (0.08, 0.09, 0.12) | Highlights: (1.0, 0.84, 0.20)
                r = Mathf.Lerp(0.08f, 1.00f, t);
                g = Mathf.Lerp(0.09f, 0.84f, t);
                b = Mathf.Lerp(0.12f, 0.20f, t);
                break;
        }

        return new Color32(
            (byte)Mathf.Clamp(Mathf.RoundToInt(r * 255.0f), 0, 255),
            (byte)Mathf.Clamp(Mathf.RoundToInt(g * 255.0f), 0, 255),
            (byte)Mathf.Clamp(Mathf.RoundToInt(b * 255.0f), 0, 255),
            pixel.a
        );
    }

    /// <summary>
    /// Processes an array of pixel Color32 in place.
    /// </summary>
    public static void ApplyFilterToPixels(Color32[] pixels, PhotoFilterType filter)
    {
        if (pixels == null || filter == PhotoFilterType.Natural) return;

        for (int i = 0; i < pixels.Length; i++)
        {
            pixels[i] = ApplyFilterToPixel(pixels[i], filter);
        }
    }

    /// <summary>
    /// Returns the UI tint color corresponding to each filter for viewport preview.
    /// </summary>
    public static Color GetFilterColorTint(PhotoFilterType filter)
    {
        return filter switch
        {
            PhotoFilterType.CyberWarm => new Color(1.0f, 0.85f, 0.60f, 0.16f),
            PhotoFilterType.CyberFrost => new Color(0.40f, 0.80f, 1.0f, 0.14f),
            PhotoFilterType.MonochromeNoir => new Color(0.5f, 0.5f, 0.5f, 0.18f),
            PhotoFilterType.ObsidianGold => new Color(1.0f, 0.84f, 0.20f, 0.20f),
            _ => Color.clear
        };
    }

    // ── Template Dimension Solver ──────────────────────────────────────────────
    public static void GetTemplateResolution(SocialShareTemplate template, out int width, out int height, out string templateKey)
    {
        switch (template)
        {
            case SocialShareTemplate.Story9x16:
                width = 1080;
                height = 1920;
                templateKey = "STORY_1080x1920";
                break;

            case SocialShareTemplate.Banner16x9:
                width = 1920;
                height = 1080;
                templateKey = "BANNER_1920x1080";
                break;

            case SocialShareTemplate.Landscape4x3:
                width = 1440;
                height = 1080;
                templateKey = "LANDSCAPE_1440x1080";
                break;

            case SocialShareTemplate.Square1x1:
            default:
                width = 1080;
                height = 1080;
                templateKey = "SQUARE_1080x1080";
                break;
        }
    }

    // ── Snapshot Capture & Flutter Bridge Sharing ──────────────────────────────
    /// <summary>
    /// Captures the current camera viewport to a PNG image on disk, encodes metadata,
    /// and sends a social share event across FlutterUnityBridge.
    /// </summary>
    public bool CaptureAndShare(string athleteName, string disciplineName, Action<string> onComplete = null)
    {
        if (TargetCamera == null)
        {
            TargetCamera = Camera.main;
            if (TargetCamera == null) return false;
        }

        GetTemplateResolution(CurrentTemplate, out int width, out int height, out string templateKey);

        string fileName = $"RunCyra_Photo_{DateTime.UtcNow:yyyyMMdd_HHmmss}_{templateKey}.png";
        string targetDir = Application.persistentDataPath;
        if (string.IsNullOrEmpty(targetDir))
        {
            targetDir = Path.Combine(Directory.GetCurrentDirectory(), "Screenshots");
        }
        if (!Directory.Exists(targetDir))
        {
            Directory.CreateDirectory(targetDir);
        }

        string fullPath = Path.Combine(targetDir, fileName);

        // 1. Render camera into RenderTexture
        RenderTexture rt = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32);
        Texture2D tex = null;
        RenderTexture prevActive = RenderTexture.active;
        RenderTexture prevTarget = TargetCamera.targetTexture;

        try
        {
            TargetCamera.targetTexture = rt;
            TargetCamera.Render();
            TargetCamera.targetTexture = null;

            RenderTexture.active = rt;
            tex = new Texture2D(width, height, TextureFormat.RGB24, false);
            tex.ReadPixels(new Rect(0, 0, width, height), 0, 0);

            // 2. Apply photographic filter to pixels if active
            if (CurrentFilter != PhotoFilterType.Natural)
            {
                Color32[] pixels = tex.GetPixels32();
                ApplyFilterToPixels(pixels, CurrentFilter);
                tex.SetPixels32(pixels);
            }

            tex.Apply();

            // 3. Encode to PNG and save to disk
            byte[] pngBytes = tex.EncodeToPNG();
            File.WriteAllBytes(fullPath, pngBytes);

            LastCapturedPath = fullPath;

            // 4. Build and dispatch Flutter Bridge share payload
            var payload = new PhotoSharePayload
            {
                type = "social_share_photo",
                filePath = fullPath,
                templateKey = templateKey,
                filterName = CurrentFilter.ToString(),
                width = width,
                height = height,
                discipline = disciplineName ?? "100m",
                athleteName = athleteName ?? "Athlete",
                shareText = $"🏅 {athleteName} in {disciplineName}! Captured in RunCyra Olympic Stadium #RunCyra #CyberAthletics",
                fileSizeBytes = pngBytes != null ? pngBytes.Length : 0,
                timestamp = DateTime.UtcNow.ToString("o")
            };

            LastSharePayload = payload;

            string json = JsonUtility.ToJson(payload);
            var bridge = FindAnyObjectByType<FlutterUnityBridge>();
            if (bridge != null)
            {
                bridge.SendToFlutterRaw(json);
            }

            OnPhotoCaptured?.Invoke(fullPath);
            onComplete?.Invoke(fullPath);
            return true;
        }
        catch (Exception ex)
        {
            Debug.LogError($"[PhotoModeController] Snapshot capture failed: {ex.Message}");
            return false;
        }
        finally
        {
            if (RenderTexture.active == rt)
            {
                RenderTexture.active = prevActive;
            }
            TargetCamera.targetTexture = prevTarget;

            if (tex != null)
            {
                DestroyImmediate(tex);
            }

            if (rt != null)
            {
                rt.DiscardContents();
                rt.Release();
                DestroyImmediate(rt);
            }
        }
    }
}
