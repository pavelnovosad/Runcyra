using System;
using TMPro;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

public class WorldOverlayController : MonoBehaviour
{
    public string overlayTitle = "Overlay";
    public string zoneId = "lab";
    public TMP_Text titleText;
    public TMP_Text bodyText;
    public Button backButton;
    public Button actionButton;
    public string actionLabel = "Open";
    public string bodyCopy = "";
    private TMP_Text _actionLabelText;
    private Transform _runtimePanelRoot;
    private Transform _previewStageRoot;
    private Transform _previewWorldRoot;
    private Transform _previewModelRoot;
    private Camera _previewCamera;
    private RenderTexture _previewTexture;
    private RawImage _previewImage;
    private TMP_Text _previewCaption;

    private struct Talent3DNode
    {
        public string id;
        public string title;
        public string branch; // "sprint", "jump", "stamina"
        public int level; // 1 to 4
        public string statKey;
        public int bonus;
        public Vector3 position;
    }

    private static readonly Talent3DNode[] TalentNodes = new[]
    {
        new Talent3DNode { id = "sp_1", title = "Block Clearance", branch = "sprint", level = 1, statKey = "reaction", bonus = 5, position = new Vector3(-0.4f, 1.3f, -0.1f) },
        new Talent3DNode { id = "sp_2", title = "Stride Cadence", branch = "sprint", level = 2, statKey = "speed", bonus = 4, position = new Vector3(-0.9f, 1.5f, -0.2f) },
        new Talent3DNode { id = "sp_3", title = "Active Adrenaline", branch = "sprint", level = 3, statKey = "speed", bonus = 6, position = new Vector3(-1.4f, 1.7f, -0.3f) },
        new Talent3DNode { id = "sp_4", title = "Tendon Elasticity", branch = "sprint", level = 4, statKey = "strength", bonus = 8, position = new Vector3(-1.9f, 1.9f, -0.4f) },
        new Talent3DNode { id = "sp_5", title = "Fast Twitch Recruiter", branch = "sprint", level = 5, statKey = "speed", bonus = 5, position = new Vector3(-2.4f, 2.1f, -0.5f) },
        new Talent3DNode { id = "sp_6", title = "Knee Drive Angle", branch = "sprint", level = 6, statKey = "technique", bonus = 6, position = new Vector3(-2.9f, 2.3f, -0.6f) },
        new Talent3DNode { id = "sp_7", title = "Spinal Stiffness", branch = "sprint", level = 7, statKey = "strength", bonus = 8, position = new Vector3(-3.4f, 2.5f, -0.7f) },
        new Talent3DNode { id = "sp_8", title = "Kinetic Surge", branch = "sprint", level = 8, statKey = "speed", bonus = 10, position = new Vector3(-3.9f, 2.7f, -0.8f) },

        new Talent3DNode { id = "jp_1", title = "Explosive Takeoff", branch = "jump", level = 1, statKey = "strength", bonus = 5, position = new Vector3(0.4f, 1.3f, -0.1f) },
        new Talent3DNode { id = "jp_2", title = "Flight Extension", branch = "jump", level = 2, statKey = "technique", bonus = 4, position = new Vector3(0.9f, 1.5f, -0.2f) },
        new Talent3DNode { id = "jp_3", title = "Gravity Defiance", branch = "jump", level = 3, statKey = "technique", bonus = 6, position = new Vector3(1.4f, 1.7f, -0.3f) },
        new Talent3DNode { id = "jp_4", title = "Limb Extension", branch = "jump", level = 4, statKey = "strength", bonus = 8, position = new Vector3(1.9f, 1.9f, -0.4f) },
        new Talent3DNode { id = "jp_5", title = "Hip Hinge Power", branch = "jump", level = 5, statKey = "strength", bonus = 5, position = new Vector3(2.4f, 2.1f, -0.5f) },
        new Talent3DNode { id = "jp_6", title = "Vertical Vector", branch = "jump", level = 6, statKey = "technique", bonus = 6, position = new Vector3(2.9f, 2.3f, -0.6f) },
        new Talent3DNode { id = "jp_7", title = "Elastic Storage", branch = "jump", level = 7, statKey = "speed", bonus = 8, position = new Vector3(3.4f, 2.5f, -0.7f) },
        new Talent3DNode { id = "jp_8", title = "Sky Launch", branch = "jump", level = 8, statKey = "strength", bonus = 10, position = new Vector3(3.9f, 2.7f, -0.8f) },

        new Talent3DNode { id = "st_1", title = "Aerobic Base", branch = "stamina", level = 1, statKey = "endurance", bonus = 5, position = new Vector3(0f, 1.4f, 0.3f) },
        new Talent3DNode { id = "st_2", title = "Lactate Clearance", branch = "stamina", level = 2, statKey = "recovery", bonus = 4, position = new Vector3(0f, 1.7f, 0.6f) },
        new Talent3DNode { id = "st_3", title = "Mitochondrial Boss", branch = "stamina", level = 3, statKey = "endurance", bonus = 6, position = new Vector3(0f, 2.0f, 0.9f) },
        new Talent3DNode { id = "st_4", title = "Core Composure", branch = "stamina", level = 4, statKey = "mental", bonus = 8, position = new Vector3(0f, 2.3f, 1.2f) },
        new Talent3DNode { id = "st_5", title = "Capillary Density", branch = "stamina", level = 5, statKey = "endurance", bonus = 5, position = new Vector3(0f, 2.6f, 1.5f) },
        new Talent3DNode { id = "st_6", title = "Heart Volume", branch = "stamina", level = 6, statKey = "recovery", bonus = 6, position = new Vector3(0f, 2.9f, 1.8f) },
        new Talent3DNode { id = "st_7", title = "Oxygen Saturation", branch = "stamina", level = 7, statKey = "endurance", bonus = 8, position = new Vector3(0f, 3.2f, 2.1f) },
        new Talent3DNode { id = "st_8", title = "Infinite Engine", branch = "stamina", level = 8, statKey = "mental", bonus = 10, position = new Vector3(0f, 3.5f, 2.4f) },
    };

    private string _selectedBranch = "sprint";
    private Vector3 _talentCameraTargetPos;
    private Vector3 _talentLookTarget;
    private GameObject _unlockEffectGo;
    private float _unlockEffectTime;
    private float _cameraShake = 0f;

    private FlutterUnityBridge _bridge;

    private void Awake()
    {
        _bridge = FindAnyObjectByType<FlutterUnityBridge>();

        if (titleText != null)
        {
            titleText.text = overlayTitle;
        }
        if (bodyText != null)
        {
            bodyText.text = bodyCopy;
        }
        if (actionButton != null)
        {
            actionButton.onClick.AddListener(OnAction);
            _actionLabelText = actionButton.GetComponentInChildren<TMP_Text>();
            if (_actionLabelText != null)
            {
                _actionLabelText.text = actionLabel;
            }
        }
        if (backButton != null)
        {
            backButton.onClick.AddListener(OnBack);
        }
        RefreshUi();
        BuildRuntimeZonePanel();
    }

    private void Update()
    {
        if (_previewModelRoot != null)
        {
            _previewModelRoot.Rotate(0f, 18f * Time.unscaledDeltaTime, 0f, Space.World);

            // Animate recovery cryo bubbles
            if (zoneId == "recovery")
            {
                for (int b = 0; b < 6; b++)
                {
                    var bubble = _previewModelRoot.Find($"CryoBubble_{b}");
                    if (bubble != null)
                    {
                        bubble.localPosition += Vector3.up * (0.3f * Time.unscaledDeltaTime);
                        if (bubble.localPosition.y > 1.5f)
                        {
                            float rx = UnityEngine.Random.Range(-0.2f, 0.2f);
                            float rz = UnityEngine.Random.Range(-0.2f, 0.2f);
                            bubble.localPosition = new Vector3(rx, 0.2f, rz);
                        }
                    }
                }
            }
            // Animate media broadcast waves
            else if (zoneId == "media")
            {
                for (int w = 0; w < 3; w++)
                {
                    var wave = _previewModelRoot.Find($"BroadcastWave_{w}");
                    if (wave != null)
                    {
                        float t = (Time.unscaledTime * 0.8f + w * 0.33f) % 1.0f;
                        wave.localScale = new Vector3(t * 0.9f, 0.005f, t * 0.9f);
                        var rend = wave.GetComponent<Renderer>();
                        if (rend != null && rend.material != null)
                        {
                            Color baseCol = new Color(0.96f, 0.44f, 0.84f);
                            rend.material.SetColor("_EmissionColor", baseCol * (2.0f * (1.0f - t)));
                        }
                    }
                }
            }
        }

        if (_cameraShake > 0f)
        {
            _cameraShake = Mathf.Max(0f, _cameraShake - 1.5f * Time.unscaledDeltaTime);
        }

        if (_previewCamera != null && zoneId == "lab" && _previewWorldRoot != null)
        {
            Vector3 targetWorldPos = _previewWorldRoot.position + _talentCameraTargetPos;
            Vector3 targetWorldLook = _previewWorldRoot.position + _talentLookTarget;

            if (_cameraShake > 0f)
            {
                targetWorldPos += new Vector3(
                    UnityEngine.Random.Range(-1f, 1f),
                    UnityEngine.Random.Range(-1f, 1f),
                    UnityEngine.Random.Range(-1f, 1f)
                ) * _cameraShake;
            }

            _previewCamera.transform.position = Vector3.Lerp(_previewCamera.transform.position, targetWorldPos, 5f * Time.unscaledDeltaTime);
            
            if (targetWorldLook - _previewCamera.transform.position != Vector3.zero)
            {
                Quaternion targetRot = Quaternion.LookRotation(targetWorldLook - _previewCamera.transform.position);
                _previewCamera.transform.rotation = Quaternion.Slerp(_previewCamera.transform.rotation, targetRot, 5f * Time.unscaledDeltaTime);
            }
        }

        if (_previewWorldRoot != null && zoneId == "lab")
        {
            // Starfield twinkling and slow rotation
            var starGrid = _previewWorldRoot.Find("TreeGraphicsContainer/StarGrid");
            if (starGrid != null)
            {
                starGrid.Rotate(0f, 0.8f * Time.unscaledDeltaTime, 0f, Space.Self);
                for (int s = 0; s < starGrid.childCount; s++)
                {
                    var star = starGrid.GetChild(s);
                    float freq = 3.5f + Mathf.Sin(star.localPosition.x * 10f) * 1.5f;
                    float phase = star.localPosition.y * 5f;
                    float twinkle = 0.3f + 0.7f * Mathf.PingPong(Time.unscaledTime * freq + phase, 1.0f);
                    var starRenderer = star.GetComponent<Renderer>();
                    if (starRenderer != null && starRenderer.material != null)
                    {
                        Color starColor = starRenderer.material.color;
                        starRenderer.material.SetColor("_EmissionColor", starColor * twinkle);
                    }
                }
            }

            // Node pulsing and satellite orbit updates
            var treeContainer = _previewWorldRoot.Find("TreeGraphicsContainer");
            if (treeContainer != null)
            {
                var state = WorldGameStateStore.Load();
                bool hasNextNode = TryGetNextLockedNode(state, _selectedBranch, out var nextNode);

                for (int i = 0; i < treeContainer.childCount; i++)
                {
                    var child = treeContainer.GetChild(i);
                    string name = child.name;
                    
                    if (name.StartsWith("Node_"))
                    {
                        string nodeId = name.Substring(5);
                        bool isUnlocked = state.unlockedTalents.Contains(nodeId);
                        bool isNext = hasNextNode && nextNode.id == nodeId;

                        float baseScale = isUnlocked ? 0.18f : isNext ? 0.15f : 0.12f;
                        float pulseFreq = isNext ? 6.0f : 2.0f;
                        float pulseAmp = isNext ? 0.03f : 0.01f;
                        float scaleFactor = baseScale + pulseAmp * Mathf.Sin(Time.unscaledTime * pulseFreq + i * 0.5f);
                        child.localScale = scaleFactor * Vector3.one;

                        if (isNext)
                        {
                            var nodeRenderer = child.GetComponent<Renderer>();
                            if (nodeRenderer != null && nodeRenderer.material != null)
                            {
                                float glow = 0.4f + 0.8f * Mathf.PingPong(Time.unscaledTime * 5f, 1f);
                                nodeRenderer.material.SetColor("_EmissionColor", new Color(0.96f, 0.68f, 0.18f) * glow);
                            }
                        }

                        // Orbiting satellites
                        for (int c = 0; c < child.childCount; c++)
                        {
                            var sat = child.GetChild(c);
                            if (sat.name.StartsWith("OrbitSat_0_"))
                            {
                                float angle = Time.unscaledTime * 2.5f + i * 1.5f;
                                sat.localPosition = new Vector3(Mathf.Cos(angle) * 1.6f, 0f, Mathf.Sin(angle) * 1.6f);
                                sat.localRotation = Quaternion.Euler(0f, -angle * Mathf.Rad2Deg, 0f);
                            }
                            else if (sat.name.StartsWith("OrbitSat_1_"))
                            {
                                float angle = -Time.unscaledTime * 3.2f + i * 0.8f;
                                sat.localPosition = new Vector3(0f, Mathf.Cos(angle) * 1.6f, Mathf.Sin(angle) * 1.6f);
                                sat.localRotation = Quaternion.Euler(angle * Mathf.Rad2Deg, 0f, 0f);
                            }
                        }
                    }
                    else if (name.StartsWith("Connector_Active_"))
                    {
                        var connRenderer = child.GetComponent<Renderer>();
                        if (connRenderer != null && connRenderer.material != null)
                        {
                            float wave = 0.5f + 0.5f * Mathf.Sin(Time.unscaledTime * 4.5f - child.localPosition.x * 2.0f - child.localPosition.y * 2.0f);
                            Color baseColor = name.Contains("sprint") ? new Color(0.20f, 0.72f, 0.96f) : 
                                              name.Contains("jump") ? new Color(0.72f, 0.52f, 0.96f) : 
                                              new Color(0.28f, 0.84f, 0.54f);
                            connRenderer.material.SetColor("_EmissionColor", baseColor * (0.3f + 1.2f * wave));
                        }
                    }
                }
            }

            // Update Scanner Ring position, scale ripple and emission color
            var scannerRing = _previewWorldRoot.Find("ScannerRing");
            if (scannerRing != null)
            {
                float scannerY = 1.0f + 2.8f * (0.5f + 0.5f * Mathf.Sin(Time.unscaledTime * 1.2f));
                scannerRing.localPosition = new Vector3(0f, scannerY, 0.5f);
                scannerRing.localScale = new Vector3(4.5f, 0.01f, 4.5f) * (1f + 0.04f * Mathf.Sin(Time.unscaledTime * 8f));
                
                var rend = scannerRing.GetComponent<Renderer>();
                if (rend != null && rend.material != null)
                {
                    Color branchCol = _selectedBranch switch
                    {
                        "sprint" => new Color(0.20f, 0.72f, 0.96f),
                        "jump" => new Color(0.72f, 0.52f, 0.96f),
                        _ => new Color(0.28f, 0.84f, 0.54f)
                    };
                    rend.material.SetColor("_EmissionColor", branchCol * (1.5f + 0.5f * Mathf.Sin(Time.unscaledTime * 4f)));
                }
            }

            // Update floating data points on coordinate pillars
            for (int p = 0; p < 4; p++)
            {
                var dataPt = _previewWorldRoot.Find($"DataPillar_{p}/PillarGlow_{p}");
                if (dataPt != null)
                {
                    float floatY = Mathf.Sin(Time.unscaledTime * 2.0f + p * Mathf.PI * 0.5f) * 0.8f;
                    dataPt.localPosition = new Vector3(0f, floatY, 0f);
                }
            }
        }

        if (_unlockEffectGo != null)
        {
            _unlockEffectTime += Time.unscaledDeltaTime;
            float duration = 0.8f;
            if (_unlockEffectTime >= duration)
            {
                Destroy(_unlockEffectGo);
                _unlockEffectGo = null;
            }
            else
            {
                float t = _unlockEffectTime / duration;
                
                var sw0 = _unlockEffectGo.transform.Find("ShockwaveSphere_0");
                if (sw0 != null)
                {
                    sw0.localScale = Vector3.one * Mathf.Lerp(0f, 1.4f, t);
                    var rend = sw0.GetComponent<Renderer>();
                    if (rend != null && rend.material != null)
                    {
                        rend.material.SetColor("_EmissionColor", new Color(1f, 0.85f, 0.4f) * (2f * (1f - t)));
                    }
                }
                
                var sw1 = _unlockEffectGo.transform.Find("ShockwaveSphere_1");
                if (sw1 != null)
                {
                    sw1.localScale = Vector3.one * Mathf.Lerp(0f, 0.9f, Mathf.Min(1f, t * 1.3f));
                    var rend = sw1.GetComponent<Renderer>();
                    if (rend != null && rend.material != null)
                    {
                        rend.material.SetColor("_EmissionColor", Color.white * (3f * (1f - t)));
                    }
                }

                var sw2 = _unlockEffectGo.transform.Find("ShockwaveSphere_2");
                if (sw2 != null)
                {
                    sw2.localScale = Vector3.one * Mathf.Lerp(0f, 2.2f, Mathf.Min(1f, t * 0.8f));
                    var rend = sw2.GetComponent<Renderer>();
                    if (rend != null && rend.material != null)
                    {
                        Color branchCol = _selectedBranch switch
                        {
                            "sprint" => new Color(0.20f, 0.72f, 0.96f),
                            "jump" => new Color(0.72f, 0.52f, 0.96f),
                            _ => new Color(0.28f, 0.84f, 0.54f)
                        };
                        rend.material.SetColor("_EmissionColor", branchCol * (2.5f * (1f - t)));
                    }
                }

                // Shards spiral expansion
                for (int s = 0; s < 12; s++)
                {
                    var shard = _unlockEffectGo.transform.Find($"Shard_{s}");
                    if (shard != null)
                    {
                        float phi = Mathf.Acos(1f - 2f * s / 12f);
                        float theta = s * Mathf.PI * 1.618033f * 2f;
                        Vector3 dir = new Vector3(
                            Mathf.Sin(phi) * Mathf.Cos(theta),
                            Mathf.Sin(phi) * Mathf.Sin(theta),
                            Mathf.Cos(phi)
                        );
                        
                        float speed = 1.6f + 0.6f * Mathf.Sin(s * 45f);
                        shard.localPosition = dir * (speed * t);
                        shard.localScale = Vector3.one * Mathf.Max(0f, 0.05f * (1f - t));
                        
                        var rend = shard.GetComponent<Renderer>();
                        if (rend != null && rend.material != null)
                        {
                            rend.material.SetColor("_EmissionColor", new Color(1f, 0.85f, 0.3f) * (3f * (1f - t)));
                        }
                    }
                }

                var lightTrans = _unlockEffectGo.transform.Find("FlashLight");
                if (lightTrans != null)
                {
                    var light = lightTrans.GetComponent<Light>();
                    if (light != null)
                    {
                        light.intensity = Mathf.Lerp(18f, 0f, t);
                    }
                }
            }
        }
    }

    private void OnDestroy()
    {
        CleanupPreviewStage();
    }

    public void Configure(string zoneId, string title, string body)
    {
        this.zoneId = zoneId;
        overlayTitle = title;
        bodyCopy = body + BuildZoneSummary(zoneId, WorldGameStateStore.Load());
        actionLabel = zoneId switch
        {
            "lab" => "Run Scan",
            "shop" => "Claim Gear",
            "museum" => "Tour Legacy",
            "gym" => "Train Power",
            "recovery" => "Recover",
            "coach" => "Set Plan",
            "nutrition" => "Fuel Up",
            "travel" => "Book Meet",
            "media" => "Go Live",
            _ => actionLabel,
        };
        RefreshUi();
        BuildRuntimeZonePanel();
    }

    private void RefreshUi()
    {
        if (titleText != null)
        {
            titleText.text = overlayTitle;
        }
        if (bodyText != null)
        {
            bodyText.text = bodyCopy;
        }
        if (_actionLabelText != null)
        {
            if (zoneId == "lab")
            {
                var state = WorldGameStateStore.Load();
                if (TryGetNextLockedNode(state, _selectedBranch, out var nextNode))
                {
                    _actionLabelText.text = $"Unlock {nextNode.title}";
                }
                else
                {
                    _actionLabelText.text = "Fully Unlocked";
                }
            }
            else
            {
                _actionLabelText.text = actionLabel;
            }
        }
    }

    private void OnAction()
    {
        var state = WorldGameStateStore.Load();
        var result = zoneId switch
        {
            "lab" => ApplyLabUpgrade(state),
            "shop" => ApplyShopReward(state),
            "museum" => ApplyMuseumReward(state),
            "gym" => ApplyGymSession(state),
            "recovery" => ApplyRecoverySession(state),
            "coach" => ApplyCoachSession(state),
            "nutrition" => ApplyNutritionSession(state),
            "travel" => ApplyTravelSession(state),
            "media" => ApplyMediaSession(state),
            _ => "No action available yet."
        };

        RaceProgressionService.ApplyMetaProgression(state);
        WorldGameStateStore.Save(state);
        bodyCopy = result + BuildZoneSummary(zoneId, state);
        RefreshUi();
        BuildRuntimeZonePanel();

        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw($"{{\"type\":\"zone_action\",\"zone\":\"{zoneId}\"}}");
        }

        // Broadcast updated state to Flutter so CareerHub coin/energy counters stay accurate
        RunCyra.Core.AppLifecycleManager.Instance?.ReloadAndBroadcastState();
    }

    private void BuildRuntimeZonePanel()
    {
        if (titleText == null || titleText.canvas == null)
        {
            return;
        }

        if (_runtimePanelRoot != null)
        {
            Destroy(_runtimePanelRoot.gameObject);
        }

        var state = WorldGameStateStore.Load();
        var root = new GameObject("RuntimeZonePanel");
        root.transform.SetParent(titleText.canvas.transform, false);
        _runtimePanelRoot = root.transform;

        var rootRect = root.AddComponent<RectTransform>();
        rootRect.anchorMin = new Vector2(0.045f, 0.26f);
        rootRect.anchorMax = new Vector2(0.955f, 0.68f);
        rootRect.offsetMin = Vector2.zero;
        rootRect.offsetMax = Vector2.zero;

        var cards = BuildZoneCards(zoneId, state);
        for (var i = 0; i < cards.Length; i++)
        {
            Color cardColor;
            if (zoneId == "lab")
            {
                string branchName = i == 0 ? "sprint" : i == 1 ? "jump" : "stamina";
                bool isSelected = (_selectedBranch == branchName);
                cardColor = isSelected ? new Color(0.12f, 0.28f, 0.44f, 0.95f) : new Color(0.05f, 0.08f, 0.14f, 0.90f);
            }
            else
            {
                cardColor = i == 0 ? new Color(0.08f, 0.22f, 0.32f, 0.92f) : new Color(0.07f, 0.11f, 0.18f, 0.90f);
            }

            var card = RuntimeUiFactory.CreatePanel(root.transform, $"ZoneCard_{i}", cardColor);
            var rect = card.rectTransform;
            var left = i * 0.335f;
            rect.anchorMin = new Vector2(left + 0.012f, 0.18f);
            rect.anchorMax = new Vector2(left + 0.315f, 0.96f);
            rect.offsetMin = Vector2.zero;
            rect.offsetMax = Vector2.zero;

            if (zoneId == "lab")
            {
                var btn = card.gameObject.AddComponent<Button>();
                string branchName = i == 0 ? "sprint" : i == 1 ? "jump" : "stamina";
                btn.onClick.AddListener(() => {
                    SelectBranch(branchName);
                });
            }

            var title = RuntimeUiFactory.CreateText(card.transform, "CardTitle", cards[i].Title, 24, TextAnchor.UpperLeft);
            RuntimeUiFactory.Stretch(title.rectTransform, 18f, 18f, 18f, 112f);

            var value = RuntimeUiFactory.CreateText(card.transform, "CardValue", cards[i].Value, 31, TextAnchor.MiddleLeft);
            RuntimeUiFactory.Stretch(value.rectTransform, 18f, 18f, 58f, 62f);

            var detail = RuntimeUiFactory.CreateText(card.transform, "CardDetail", cards[i].Detail, 18, TextAnchor.LowerLeft);
            RuntimeUiFactory.Stretch(detail.rectTransform, 18f, 18f, 114f, 18f);

            var fillBack = RuntimeUiFactory.CreatePanel(card.transform, "FillBack", new Color(0.02f, 0.035f, 0.055f, 0.92f));
            var fillBackRect = fillBack.rectTransform;
            fillBackRect.anchorMin = new Vector2(0.06f, 0.08f);
            fillBackRect.anchorMax = new Vector2(0.94f, 0.13f);
            fillBackRect.offsetMin = Vector2.zero;
            fillBackRect.offsetMax = Vector2.zero;

            var fill = RuntimeUiFactory.CreatePanel(fillBack.transform, "Fill", cards[i].Color);
            var fillRect = fill.rectTransform;
            fillRect.anchorMin = Vector2.zero;
            fillRect.anchorMax = new Vector2(Mathf.Clamp01(cards[i].Progress), 1f);
            fillRect.offsetMin = Vector2.zero;
            fillRect.offsetMax = Vector2.zero;
        }

        var footer = RuntimeUiFactory.CreateText(root.transform, "ZoneFooter", BuildZoneFooter(zoneId, state), 20, TextAnchor.MiddleCenter);
        var footerRect = footer.rectTransform;
        footerRect.anchorMin = new Vector2(0.02f, 0.00f);
        footerRect.anchorMax = new Vector2(0.98f, 0.14f);
        footerRect.offsetMin = Vector2.zero;
        footerRect.offsetMax = Vector2.zero;

        if (zoneId == "shop")
        {
            BuildShopPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "museum")
        {
            BuildMuseumPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "lab")
        {
            BuildTalentTreePreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "coach")
        {
            BuildCoachOfficePreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "gym")
        {
            BuildGymPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "recovery")
        {
            BuildRecoveryPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "nutrition")
        {
            BuildNutritionPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "travel")
        {
            BuildTravelPreview(titleText.canvas.transform, state);
        }
        else if (zoneId == "media")
        {
            BuildMediaPreview(titleText.canvas.transform, state);
        }
        else
        {
            CleanupPreviewStage();
        }
    }

    private void BuildShopPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "ShopPreviewPanel", new Color(0.03f, 0.06f, 0.10f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.69f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "PreviewTitle", "Athlete Preview", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 192f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "PreviewImageFrame", new Color(0.01f, 0.02f, 0.035f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.20f);
        imageRect.anchorMax = new Vector2(0.92f, 0.80f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "PreviewCaption", BuildPreviewCaption(state), 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 196f, 18f);

        var stageRoot = new GameObject("ShopPreviewStage").transform;
        stageRoot.position = new Vector3(500f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);
        CreatePreviewDisplayAccents(stageRoot);

        var athleteRoot = new GameObject("ShopPreviewAthlete").transform;
        athleteRoot.SetParent(stageRoot, false);
        athleteRoot.localPosition = new Vector3(0f, 0.05f, 0f);
        athleteRoot.localRotation = Quaternion.Euler(0f, 180f, 0f);
        athleteRoot.localScale = Vector3.one * 0.95f;
        WorldRuntimeEnhancer.EnsureRunner(stageRoot, athleteRoot);
        WorldRuntimeEnhancer.ApplyAthleteAppearance(athleteRoot, state);
        _previewModelRoot = athleteRoot;

        var cameraRoot = new GameObject("ShopPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.45f, 3.1f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 1.18f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 28f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildMuseumPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "MuseumPreviewPanel", new Color(0.05f, 0.05f, 0.09f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "MuseumPreviewTitle", "Legacy Display", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "MuseumPreviewImageFrame", new Color(0.02f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "MuseumPreviewCaption", BuildMuseumCaption(state), 16, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("MuseumPreviewStage").transform;
        stageRoot.position = new Vector3(520f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);
        CreateMuseumDisplayAccents(stageRoot, state);

        var cameraRoot = new GameObject("MuseumPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.6f, 3.3f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 1.28f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 28f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void CleanupPreviewStage()
    {
        if (_previewCamera != null)
        {
            Destroy(_previewCamera.gameObject);
            _previewCamera = null;
        }

        if (_previewTexture != null)
        {
            _previewTexture.Release();
            Destroy(_previewTexture);
            _previewTexture = null;
        }

        if (_previewStageRoot != null)
        {
            Destroy(_previewStageRoot.gameObject);
            _previewStageRoot = null;
        }

        if (_previewWorldRoot != null)
        {
            Destroy(_previewWorldRoot.gameObject);
            _previewWorldRoot = null;
        }

        _previewModelRoot = null;
        _previewImage = null;
        _previewCaption = null;
    }

    private static string BuildPreviewCaption(WorldGameState state)
    {
        state ??= new WorldGameState();
        return $"{state.runnerGender} | {state.runnerBodyType}\nKit {FormatKit(state.runnerKitKey)} | Hair {state.runnerHairStyle}\nBib {state.runnerBibNumber} | Spikes ready";
    }

    private static string BuildMuseumCaption(WorldGameState state)
    {
        state ??= new WorldGameState();
        string headline = CareerStatsService.BuildCareerHeadline(state);
        string stats    = CareerStatsService.BuildMilestoneText(state);
        return $"{headline}\nMedals G{state.goldMedals} / S{state.silverMedals} / B{state.bronzeMedals}\n{stats}";
    }

    private static void CreatePreviewPedestal(Transform parent)
    {
        var pedestal = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        pedestal.name = "PreviewPedestal";
        pedestal.transform.SetParent(parent, false);
        pedestal.transform.localPosition = new Vector3(0f, 0.22f, 0f);
        pedestal.transform.localScale = new Vector3(1.5f, 0.22f, 1.5f);
        ApplyPreviewMaterial(pedestal.GetComponent<Renderer>(), new Color(0.07f, 0.09f, 0.11f), 0.22f, 0.44f);
        Destroy(pedestal.GetComponent<Collider>());

        var glow = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        glow.name = "PreviewPedestalGlow";
        glow.transform.SetParent(parent, false);
        glow.transform.localPosition = new Vector3(0f, 0.235f, 0f);
        glow.transform.localScale = new Vector3(1.12f, 0.02f, 1.12f);
        ApplyPreviewMaterial(glow.GetComponent<Renderer>(), new Color(0.08f, 0.82f, 0.98f), 0f, 0.78f, new Color(0.02f, 0.24f, 0.34f));
        Destroy(glow.GetComponent<Collider>());

        var backPanel = GameObject.CreatePrimitive(PrimitiveType.Cube);
        backPanel.name = "PreviewBackdrop";
        backPanel.transform.SetParent(parent, false);
        backPanel.transform.localPosition = new Vector3(0f, 1.55f, -0.92f);
        backPanel.transform.localScale = new Vector3(2.15f, 2.75f, 0.05f);
        ApplyPreviewMaterial(backPanel.GetComponent<Renderer>(), new Color(0.05f, 0.08f, 0.12f), 0f, 0.32f);
        Destroy(backPanel.GetComponent<Collider>());
    }

    private static void CreatePreviewLighting(Transform parent)
    {
        CreatePreviewLight(parent, "KeyLight", new Vector3(1.45f, 2.35f, 1.6f), new Color(1f, 0.93f, 0.84f), 1.55f, 8f);
        CreatePreviewLight(parent, "FillLight", new Vector3(-1.25f, 1.95f, 1.4f), new Color(0.72f, 0.84f, 1f), 0.95f, 7f);
        CreatePreviewLight(parent, "RimLight", new Vector3(0f, 2.2f, -1.25f), new Color(0.24f, 0.86f, 1f), 1.15f, 6f);
    }

    private static void CreatePreviewDisplayAccents(Transform parent)
    {
        for (var i = 0; i < 2; i++)
        {
            var side = i == 0 ? -1f : 1f;
            var pillar = GameObject.CreatePrimitive(PrimitiveType.Cube);
            pillar.name = $"PreviewAccentPillar_{i}";
            pillar.transform.SetParent(parent, false);
            pillar.transform.localPosition = new Vector3(side * 1.55f, 1.05f, -0.55f);
            pillar.transform.localScale = new Vector3(0.16f, 2.0f, 0.16f);
            ApplyPreviewMaterial(pillar.GetComponent<Renderer>(), new Color(0.08f, 0.10f, 0.14f), 0.16f, 0.54f);
            Destroy(pillar.GetComponent<Collider>());

            var cap = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            cap.name = $"PreviewAccentGlow_{i}";
            cap.transform.SetParent(parent, false);
            cap.transform.localPosition = new Vector3(side * 1.55f, 2.25f, -0.55f);
            cap.transform.localScale = new Vector3(0.22f, 0.22f, 0.22f);
            ApplyPreviewMaterial(cap.GetComponent<Renderer>(), i == 0 ? new Color(0.95f, 0.68f, 0.18f) : new Color(0.08f, 0.82f, 0.98f), 0f, 0.78f, i == 0 ? new Color(0.22f, 0.12f, 0.02f) : new Color(0.02f, 0.24f, 0.34f));
            Destroy(cap.GetComponent<Collider>());
        }
    }

    private static void CreateMuseumDisplayAccents(Transform parent, WorldGameState state)
    {
        state ??= new WorldGameState();
        var podium = GameObject.CreatePrimitive(PrimitiveType.Cube);
        podium.name = "MuseumPodium";
        podium.transform.SetParent(parent, false);
        podium.transform.localPosition = new Vector3(0f, 0.42f, -0.18f);
        podium.transform.localScale = new Vector3(2.45f, 0.18f, 1.45f);
        ApplyPreviewMaterial(podium.GetComponent<Renderer>(), new Color(0.08f, 0.09f, 0.12f), 0.14f, 0.48f);
        Destroy(podium.GetComponent<Collider>());

        CreateMuseumTrophy(parent, new Vector3(-0.86f, 0.56f, -0.02f), new Color(0.74f, 0.76f, 0.80f), Mathf.Max(1, state.silverMedals));
        CreateMuseumTrophy(parent, new Vector3(0f, 0.76f, -0.08f), new Color(0.96f, 0.74f, 0.20f), Mathf.Max(1, state.goldMedals));
        CreateMuseumTrophy(parent, new Vector3(0.86f, 0.48f, -0.02f), new Color(0.74f, 0.48f, 0.26f), Mathf.Max(1, state.bronzeMedals));

        var recordWall = GameObject.CreatePrimitive(PrimitiveType.Cube);
        recordWall.name = "MuseumRecordWall";
        recordWall.transform.SetParent(parent, false);
        recordWall.transform.localPosition = new Vector3(0f, 1.52f, -0.92f);
        recordWall.transform.localScale = new Vector3(2.25f, 2.6f, 0.06f);
        ApplyPreviewMaterial(recordWall.GetComponent<Renderer>(), new Color(0.06f, 0.08f, 0.12f), 0f, 0.34f);
        Destroy(recordWall.GetComponent<Collider>());

        var heritageArc = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        heritageArc.name = "MuseumHeritageArc";
        heritageArc.transform.SetParent(parent, false);
        heritageArc.transform.localPosition = new Vector3(0f, 1.46f, 0.22f);
        heritageArc.transform.localScale = new Vector3(1.62f, 0.04f, 1.62f);
        ApplyPreviewMaterial(heritageArc.GetComponent<Renderer>(), new Color(0.96f, 0.74f, 0.20f), 0.04f, 0.86f, new Color(0.18f, 0.12f, 0.02f));
        Destroy(heritageArc.GetComponent<Collider>());

        var legacyPlinth = GameObject.CreatePrimitive(PrimitiveType.Cube);
        legacyPlinth.name = "MuseumLegacyPlinth";
        legacyPlinth.transform.SetParent(parent, false);
        legacyPlinth.transform.localPosition = new Vector3(0f, 0.32f, 0.54f);
        legacyPlinth.transform.localScale = new Vector3(1.46f, 0.12f, 0.34f);
        ApplyPreviewMaterial(legacyPlinth.GetComponent<Renderer>(), new Color(0.10f, 0.11f, 0.16f), 0.16f, 0.58f);
        Destroy(legacyPlinth.GetComponent<Collider>());

        var legacyBar = GameObject.CreatePrimitive(PrimitiveType.Cube);
        legacyBar.name = "MuseumLegacyBar";
        legacyBar.transform.SetParent(parent, false);
        legacyBar.transform.localPosition = new Vector3(0f, 0.40f, 0.53f);
        legacyBar.transform.localScale = new Vector3(Mathf.Lerp(0.48f, 1.24f, Mathf.Clamp01((state.prestige + state.personalRecords.Count * 2f) / 24f)), 0.04f, 0.10f);
        ApplyPreviewMaterial(legacyBar.GetComponent<Renderer>(), new Color(0.08f, 0.82f, 0.98f), 0.02f, 0.76f, new Color(0.02f, 0.24f, 0.34f));
        Destroy(legacyBar.GetComponent<Collider>());

        for (var i = 0; i < Mathf.Min(4, Mathf.Max(1, state.personalRecords.Count)); i++)
        {
            var plaque = GameObject.CreatePrimitive(PrimitiveType.Cube);
            plaque.name = $"MuseumRecordPlaque_{i}";
            plaque.transform.SetParent(parent, false);
            plaque.transform.localPosition = new Vector3(0f, 2.18f - i * 0.42f, -0.84f);
            plaque.transform.localScale = new Vector3(1.55f - i * 0.12f, 0.14f, 0.03f);
            ApplyPreviewMaterial(plaque.GetComponent<Renderer>(), i == 0 ? new Color(0.08f, 0.82f, 0.98f) : new Color(0.96f, 0.68f, 0.18f), 0f, 0.72f, i == 0 ? new Color(0.02f, 0.24f, 0.34f) : new Color(0.22f, 0.12f, 0.02f));
            Destroy(plaque.GetComponent<Collider>());
        }

        var heroDisc = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        heroDisc.name = "MuseumHeroDisc";
        heroDisc.transform.SetParent(parent, false);
        heroDisc.transform.localPosition = new Vector3(0f, 1.02f, 0.04f);
        heroDisc.transform.localScale = new Vector3(0.26f, 0.02f, 0.26f);
        ApplyPreviewMaterial(heroDisc.GetComponent<Renderer>(), ResolveLegacyAccent(state), 0.06f, 0.84f, ResolveLegacyAccent(state) * 0.16f);
        Destroy(heroDisc.GetComponent<Collider>());
    }

    private static void CreateMuseumTrophy(Transform parent, Vector3 localPosition, Color color, int heightFactor)
    {
        var trophyRoot = new GameObject("MuseumTrophy").transform;
        trophyRoot.SetParent(parent, false);
        trophyRoot.localPosition = localPosition;

        var baseBlock = GameObject.CreatePrimitive(PrimitiveType.Cube);
        baseBlock.name = "Base";
        baseBlock.transform.SetParent(trophyRoot, false);
        baseBlock.transform.localPosition = new Vector3(0f, 0.08f, 0f);
        baseBlock.transform.localScale = new Vector3(0.34f, 0.16f, 0.34f);
        ApplyPreviewMaterial(baseBlock.GetComponent<Renderer>(), new Color(0.08f, 0.09f, 0.12f), 0.18f, 0.42f);
        Destroy(baseBlock.GetComponent<Collider>());

        var stem = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        stem.name = "Stem";
        stem.transform.SetParent(trophyRoot, false);
        stem.transform.localPosition = new Vector3(0f, 0.30f + Mathf.Min(0.18f, heightFactor * 0.01f), 0f);
        stem.transform.localScale = new Vector3(0.07f, 0.30f + Mathf.Min(0.18f, heightFactor * 0.01f), 0.07f);
        ApplyPreviewMaterial(stem.GetComponent<Renderer>(), color, 0.12f, 0.74f, color * 0.12f);
        Destroy(stem.GetComponent<Collider>());

        var cup = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        cup.name = "Cup";
        cup.transform.SetParent(trophyRoot, false);
        cup.transform.localPosition = new Vector3(0f, 0.72f + Mathf.Min(0.20f, heightFactor * 0.01f), 0f);
        cup.transform.localScale = new Vector3(0.30f, 0.22f, 0.30f);
        ApplyPreviewMaterial(cup.GetComponent<Renderer>(), color, 0.10f, 0.82f, color * 0.16f);
        Destroy(cup.GetComponent<Collider>());
    }

    private static void CreatePreviewLight(Transform parent, string name, Vector3 localPosition, Color color, float intensity, float range)
    {
        var lightRoot = new GameObject(name);
        lightRoot.transform.SetParent(parent, false);
        lightRoot.transform.localPosition = localPosition;
        var light = lightRoot.AddComponent<Light>();
        light.type = LightType.Point;
        light.color = color;
        light.intensity = intensity;
        light.range = range;
        light.shadows = LightShadows.None;
    }

    private static void ApplyPreviewMaterial(Renderer renderer, Color color, float metallic, float smoothness, Color? emission = null)
    {
        if (renderer == null)
        {
            return;
        }

        var shader = Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard");
        var material = new Material(shader)
        {
            color = color
        };
        material.SetFloat("_Metallic", metallic);
        material.SetFloat("_Glossiness", smoothness);
        if (emission.HasValue)
        {
            material.EnableKeyword("_EMISSION");
            material.SetColor("_EmissionColor", emission.Value);
        }
        renderer.sharedMaterial = material;
    }

    private readonly struct ZoneCard
    {
        public readonly string Title;
        public readonly string Value;
        public readonly string Detail;
        public readonly float Progress;
        public readonly Color Color;

        public ZoneCard(string title, string value, string detail, float progress, Color color)
        {
            Title = title;
            Value = value;
            Detail = detail;
            Progress = progress;
            Color = color;
        }
    }

    private static ZoneCard[] BuildZoneCards(string zoneId, WorldGameState state)
    {
        state ??= new WorldGameState();
        return zoneId switch
        {
            "shop" => new[]
            {
                new ZoneCard("Coins", state.coins.ToString(), "Use coins for kits, spikes and styles", state.coins / 52f, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
                new ZoneCard("Sponsor", $"Level {state.sponsorLevel}", "Prestige and fans unlock better deals", state.sponsorLevel / 3f, new Color(0.20f, 0.72f, 0.96f, 0.95f)),
                new ZoneCard("Look", $"{FormatKit(state.runnerKitKey)} / {state.runnerHairStyle}", "Equipped for the next 3D stadium start", HasInventory(state, "kit_pro_circuit") ? 1f : 0.35f, new Color(0.20f, 0.92f, 0.74f, 0.95f)),
            },
            "museum" => new[]
            {
                new ZoneCard("Prestige", state.prestige.ToString(), "6 unlocks National Stadium tier", state.prestige / 6f, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
                new ZoneCard("Fans", state.fans.ToString(), "Fans amplify sponsor reach", state.fans / 1500f, new Color(0.28f, 0.84f, 0.54f, 0.95f)),
                new ZoneCard("Legacy", BuildLegacyCardValue(state), BuildLegacyHeadline(state), Mathf.Clamp01((state.personalRecords.Count + state.goldMedals * 2f + state.prestige * 0.5f) / 18f), ResolveLegacyAccent(state)),
            },
            "gym" => new[]
            {
                // Show XP-based stat levels (0–20 scale) so progression reflects actual training.
                new ZoneCard("Speed Lv",    $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed)}/100",    "Max velocity ceiling",      AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed)    / (float)AthleteXPService.MaxStatLevel, new Color(0.20f, 0.72f, 0.96f, 0.95f)),
                new ZoneCard("Strength Lv", $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100", "Plyometric and block power", AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength) / (float)AthleteXPService.MaxStatLevel, new Color(0.96f, 0.38f, 0.28f, 0.95f)),
                new ZoneCard("Risk", $"{state.injuryRisk}%", "High load raises risk", 1f - state.injuryRisk / 100f, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
            },
            "recovery" => new[]
            {
                new ZoneCard("Energy", $"{state.energy}/100", "Race readiness", state.energy / 100f, new Color(0.42f, 0.92f, 0.60f, 0.95f)),
                new ZoneCard("Endurance Lv", $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100", "Aerobic base", AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance) / (float)AthleteXPService.MaxStatLevel, new Color(0.28f, 0.84f, 0.96f, 0.95f)),
                new ZoneCard("Injury Risk", $"{state.injuryRisk}%", "Keep this low", 1f - state.injuryRisk / 100f, new Color(0.96f, 0.58f, 0.20f, 0.95f)),
            },
            "lab" => BuildLabCards(state),
            "coach" => BuildCoachCards(state),
            "nutrition" => new[]
            {
                new ZoneCard("Energy", $"{state.energy}/100", "Fuel availability", state.energy / 100f, new Color(0.42f, 0.92f, 0.36f, 0.95f)),
                new ZoneCard("Endurance Lv", $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100", "Speed endurance capacity", AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance) / (float)AthleteXPService.MaxStatLevel, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
                new ZoneCard("Weather", FormatWeather(state.currentWeather), "Plan fueling for conditions", WeatherProgress(state.currentWeather), new Color(0.20f, 0.72f, 0.96f, 0.95f)),
            },
            "travel" => new[]
            {
                new ZoneCard("National", $"#{state.nationalRank}", "Rank improves with medals", Mathf.Clamp01(1f - state.nationalRank / 900f), new Color(0.20f, 0.72f, 0.96f, 0.95f)),
                new ZoneCard("World", $"#{state.worldRank}", "Global progression", Mathf.Clamp01(1f - state.worldRank / 6000f), new Color(0.72f, 0.52f, 0.96f, 0.95f)),
                new ZoneCard("Meet", FormatMeet(state.nextMeetId), "Current invitation", MeetTierProgress(state.nextMeetId), new Color(0.96f, 0.68f, 0.18f, 0.95f)),
            },
            "media" => new[]
            {
                new ZoneCard("Fans", state.fans.ToString(), "Audience growth", state.fans / 1500f, new Color(0.96f, 0.44f, 0.84f, 0.95f)),
                new ZoneCard("Prestige", state.prestige.ToString(), "Unlocks invites and sponsors", state.prestige / 20f, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
                new ZoneCard("Morale", $"{state.morale}/100", "Pressure confidence", state.morale / 100f, new Color(0.42f, 0.92f, 0.60f, 0.95f)),
            },
            _ => new[]
            {
                new ZoneCard("Lab Level", $"L{state.labLevel}", "Upgrades improve form gains", state.labLevel / 8f, new Color(0.20f, 0.72f, 0.96f, 0.95f)),
                new ZoneCard("Form", $"{state.form}/100", "Better form reduces race variance", state.form / 100f, new Color(0.38f, 0.92f, 0.36f, 0.95f)),
                new ZoneCard("Energy", $"{state.energy}/100", "Scans cost energy but sharpen readiness", state.energy / 100f, new Color(0.96f, 0.58f, 0.20f, 0.95f)),
            },
        };
    }

    private static bool TryGetNextLockedNode(WorldGameState state, string branch, out Talent3DNode node)
    {
        node = default;
        for (int lv = 1; lv <= 8; lv++)
        {
            bool found = false;
            Talent3DNode foundNode = default;
            for (int i = 0; i < TalentNodes.Length; i++)
            {
                if (TalentNodes[i].branch == branch && TalentNodes[i].level == lv)
                {
                    foundNode = TalentNodes[i];
                    found = true;
                    break;
                }
            }
            if (found && !state.unlockedTalents.Contains(foundNode.id))
            {
                node = foundNode;
                return true;
            }
        }
        return false;
    }

    private static ZoneCard[] BuildLabCards(WorldGameState state)
    {
        state ??= new WorldGameState();
        
        int sprintCount = 0;
        int jumpCount = 0;
        int staminaCount = 0;

        for (int i = 0; i < TalentNodes.Length; i++)
        {
            var node = TalentNodes[i];
            if (state.unlockedTalents.Contains(node.id))
            {
                if (node.branch == "sprint") sprintCount++;
                else if (node.branch == "jump") jumpCount++;
                else if (node.branch == "stamina") staminaCount++;
            }
        }

        string sprintDetail = TryGetNextLockedNode(state, "sprint", out var spNext) 
            ? $"Next: {spNext.title} (+{spNext.bonus} {spNext.statKey})" 
            : "Fully Unlocked";
        
        string jumpDetail = TryGetNextLockedNode(state, "jump", out var jpNext) 
            ? $"Next: {jpNext.title} (+{jpNext.bonus} {jpNext.statKey})" 
            : "Fully Unlocked";

        string staminaDetail = TryGetNextLockedNode(state, "stamina", out var stNext) 
            ? $"Next: {stNext.title} (+{stNext.bonus} {stNext.statKey})" 
            : "Fully Unlocked";

        return new[]
        {
            new ZoneCard("Sprint Constellation", $"{sprintCount}/8 Unlocked", sprintDetail, sprintCount / 8f, new Color(0.20f, 0.72f, 0.96f, 0.95f)),
            new ZoneCard("Jump Constellation", $"{jumpCount}/8 Unlocked", jumpDetail, jumpCount / 8f, new Color(0.72f, 0.52f, 0.96f, 0.95f)),
            new ZoneCard("Stamina Constellation", $"{staminaCount}/8 Unlocked", staminaDetail, staminaCount / 8f, new Color(0.28f, 0.84f, 0.54f, 0.95f)),
        };
    }

    private static ZoneCard[] BuildCoachCards(WorldGameState state)
    {
        state ??= new WorldGameState();
        string evN = (state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isLJ  = evN == "LJ" || evN == "LONG JUMP";
        bool isTJ  = evN == "TJ" || evN == "TRIPLE JUMP";

        if (isLJ || isTJ)
        {
            string phaseHint = isTJ
                ? "Hop / Step / Jump phase balance"
                : "Takeoff angle and landing reach";
            return new[]
            {
                new ZoneCard("Technique Lv",  $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique)}/100",  "Board precision & flight mechanics", AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique) / (float)AthleteXPService.MaxStatLevel, new Color(0.72f, 0.52f, 0.96f, 0.95f)),
                new ZoneCard("Strength Lv",   $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100",   "Plyometric power for take-off",      AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength) / (float)AthleteXPService.MaxStatLevel, new Color(0.96f, 0.38f, 0.28f, 0.95f)),
                new ZoneCard("Phase",      state.careerPhase,         phaseHint,
                    state.careerPhase == "pro" ? 0.75f : state.careerPhase == "veteran" ? 1f : 0.35f,
                    new Color(0.20f, 0.72f, 0.96f, 0.95f)),
            };
        }

        return new[]
        {
            new ZoneCard("Technique Lv", $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique)}/100", "Mechanics and hurdles",    AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique)   / (float)AthleteXPService.MaxStatLevel, new Color(0.72f, 0.52f, 0.96f, 0.95f)),
            new ZoneCard("Mental Lv",    $"{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus)}/100", "Composure under pressure", AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus) / (float)AthleteXPService.MaxStatLevel, new Color(0.96f, 0.68f, 0.18f, 0.95f)),
            new ZoneCard("Phase",     state.careerPhase,        "Career development stage",
                state.careerPhase == "pro" ? 0.75f : state.careerPhase == "veteran" ? 1f : 0.35f,
                new Color(0.20f, 0.72f, 0.96f, 0.95f)),
        };
    }

    private static string BuildZoneFooter(string zoneId, WorldGameState state)
    {
        state ??= new WorldGameState();
        return zoneId switch
        {
            "shop" => $"Appearance: {state.runnerGender} | {state.runnerBodyType} | bib {state.runnerBibNumber} | Sponsor path {(state.sponsorLevel < 1 ? "Prestige 3" : state.sponsorLevel < 2 ? "500 fans" : "1500 fans + prestige 12")}.",
            "museum" => $"Legacy: {BuildLegacyHeadline(state)} | Stadium tier {state.stadiumTier}",
            "gym" => $"Gym L{state.gymLevel} | Cost next upgrade: {10 + state.gymLevel * 6} coins | Recover after heavy work.",
            "recovery" => $"Recovery L{state.recoveryLevel} | Best before championships and hard sprint sessions.",
            "coach" => BuildCoachFooter(state),
            "lab" => BuildLabFooter(state),
            "nutrition" => $"Nutrition L{state.nutritionCenterLevel} | Race-day boost depends on weather and event length.",
            "travel" => $"Prestige {state.prestige} unlocks better invitations | Season score {state.seasonScore}.",
            "media" => $"Fans drive sponsor tiers | Sponsor level {state.sponsorLevel}.",
            _ => $"Next lab upgrade cost: {18 + state.labLevel * 10} coins | Coach: {Fallback(state.lastCoachTip, "Run a race to generate a coaching note.")}",
        };
    }

    private static string BuildCoachFooter(WorldGameState state)
    {
        string evN = (state?.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isLJ  = evN == "LJ" || evN == "LONG JUMP";
        bool isTJ  = evN == "TJ" || evN == "TRIPLE JUMP";
        string extra = (isLJ || isTJ) ? $" | Strength Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100 | Mental Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus)}/100" : "";
        return $"Next meet {FormatMeet(state?.nextMeetId)} | Cue: {Fallback(state?.lastCoachTip, "Book a race or run a lab scan.")}{extra}";
    }

    private static string BuildLabFooter(WorldGameState state)
    {
        state ??= new WorldGameState();
        return $"Laboratory: Earn Talent Points in meets to unlock skills | Talent Points: {state.talentPoints}";
    }

    private static string FormatWeather(string weather)
    {
        return string.IsNullOrEmpty(weather) ? "Clear" : char.ToUpperInvariant(weather[0]) + weather.Substring(1);
    }

    private static float WeatherProgress(string weather)
    {
        return weather switch
        {
            "rain" => 0.38f,
            "cold" => 0.54f,
            "hot" => 0.48f,
            _ => 0.82f,
        };
    }

    private static string FormatMeet(string meetId)
    {
        if (string.IsNullOrEmpty(meetId))
        {
            return "Local";
        }

        return meetId.Replace('_', ' ');
    }

    /// Progress bar fill (0–1) for the meet invitation card.
    /// Order matters: "continental" must precede "national" (it contains it as a substring).
    private static float MeetTierProgress(string meetId)
    {
        if (string.IsNullOrEmpty(meetId)) return 0.20f;
        if (meetId.StartsWith("diamond",     System.StringComparison.OrdinalIgnoreCase)) return 1.00f;
        if (meetId.StartsWith("world",       System.StringComparison.OrdinalIgnoreCase)) return 0.95f;
        if (meetId.StartsWith("continental", System.StringComparison.OrdinalIgnoreCase)) return 0.80f;
        if (meetId.StartsWith("national",    System.StringComparison.OrdinalIgnoreCase)) return 0.60f;
        if (meetId.StartsWith("regional",    System.StringComparison.OrdinalIgnoreCase)) return 0.38f;
        return 0.20f;
    }

    private static string FormatKit(string kitKey)
    {
        if (string.IsNullOrEmpty(kitKey))
        {
            return "Default";
        }

        return kitKey.Replace('_', ' ');
    }

    private static string BuildLegacyHeadline(WorldGameState state)
    {
        if (state == null)
        {
            return "Build the first chapter";
        }

        if (state.recentResults != null && state.recentResults.Count > 0)
        {
            var latest  = state.recentResults[0];
            var place   = latest.place > 0 ? $"P{latest.place}" : "Result";
            var pb      = latest.personalBest ? " | new PR" : string.Empty;
            string latestFmt = CareerStatsService.FormatPB(latest.eventName, latest.finishTime);
            return $"{latest.eventName} {place} in {latestFmt}{pb}";
        }

        var record = GetBestPersonalRecord(state);
        if (record != null)
        {
            string recFmt = CareerStatsService.FormatPB(record.eventName, record.bestTime);
            return $"Top mark {record.eventName} {recFmt}";
        }

        return "No official legacy result yet";
    }

    private static string BuildLegacyCardValue(WorldGameState state)
    {
        var record = GetBestPersonalRecord(state);
        if (record != null)
        {
            string valFmt = CareerStatsService.FormatPB(record.eventName, record.bestTime);
            return $"{record.eventName} {valFmt}";
        }

        return state.goldMedals > 0 ? $"{state.goldMedals} gold" : "Opening season";
    }

    private static Color ResolveLegacyAccent(WorldGameState state)
    {
        if (state != null)
        {
            if (state.goldMedals > 0)
            {
                return new Color(0.96f, 0.72f, 0.18f, 0.95f);
            }
            if (state.silverMedals > 0)
            {
                return new Color(0.74f, 0.80f, 0.88f, 0.95f);
            }
            if (state.bronzeMedals > 0)
            {
                return new Color(0.74f, 0.48f, 0.26f, 0.95f);
            }
        }

        return new Color(0.20f, 0.72f, 0.96f, 0.95f);
    }

    private static WorldPersonalRecordEntry GetBestPersonalRecord(WorldGameState state)
    {
        if (state?.personalRecords == null || state.personalRecords.Count == 0)
        {
            return null;
        }

        // Prefer the record for the current focus event.  If not found, fall back to
        // the "best" single-value record (lowest time for track, highest distance for field).
        string focEv  = state.focusEvent ?? "100m";
        string focEvN = focEv.ToUpperInvariant();
        bool isFocusField = focEvN == "LJ" || focEvN == "LONG JUMP" || focEvN == "TJ" || focEvN == "TRIPLE JUMP";

        WorldPersonalRecordEntry best = null;

        for (var i = 0; i < state.personalRecords.Count; i++)
        {
            var current = state.personalRecords[i];
            if (current == null || current.bestTime <= 0f)
                continue;

            // Current focus event takes priority — return immediately.
            if (string.Equals(current.eventName, focEv, System.StringComparison.OrdinalIgnoreCase))
                return current;

            // Fallback: for field events pick the highest value (farther = better);
            //           for track events pick the lowest value (faster = better).
            bool isBetter = best == null ||
                (isFocusField ? current.bestTime > best.bestTime : current.bestTime < best.bestTime);
            if (isBetter) best = current;
        }

        return best;
    }

    private string ApplyLabUpgrade(WorldGameState state)
    {
        if (TryGetNextLockedNode(state, _selectedBranch, out var nextNode))
        {
            if (state.talentPoints < 1)
            {
                return $"Unable to unlock {nextNode.title}.\nRequires 1 Talent Point (current: {state.talentPoints}).\nEarn Talent Points in meets to unlock skills.";
            }

            state.talentPoints--;
            state.unlockedTalents.Add(nextNode.id);

            string statName = "";
            if (nextNode.statKey == "reaction") { state.reaction = Mathf.Clamp(state.reaction + nextNode.bonus, 1, 100); statName = "Reaction"; }
            else if (nextNode.statKey == "speed") { state.speed = Mathf.Clamp(state.speed + nextNode.bonus, 1, 100); statName = "Speed"; }
            else if (nextNode.statKey == "strength") { state.strength = Mathf.Clamp(state.strength + nextNode.bonus, 1, 100); statName = "Strength"; }
            else if (nextNode.statKey == "technique") { state.technique = Mathf.Clamp(state.technique + nextNode.bonus, 1, 100); statName = "Technique"; }
            else if (nextNode.statKey == "endurance") { state.endurance = Mathf.Clamp(state.endurance + nextNode.bonus, 1, 100); statName = "Endurance"; }
            else if (nextNode.statKey == "recovery") { state.recovery = Mathf.Clamp(state.recovery + nextNode.bonus, 1, 100); statName = "Recovery"; }
            else if (nextNode.statKey == "mental") { state.mental = Mathf.Clamp(state.mental + nextNode.bonus, 1, 100); statName = "Mental Focus"; }

            TriggerUnlockEffect(nextNode.position);

            return $"Unlocked Talent: {nextNode.title}!\n+{nextNode.bonus} {statName} | Remaining Talent Points: {state.talentPoints}.";
        }
        else
        {
            return $"All nodes in the {_selectedBranch} branch are already unlocked!";
        }
    }

    private static string ApplyShopReward(WorldGameState state)
    {
        SponsorContractService.EnsureBestAvailableContract(state);
        if (state.coins >= 35 && !HasInventory(state, "kit_pro_circuit"))
        {
            state.coins -= 35;
            state.runnerKitKey = "pro_circuit";
            state.runnerKitColorValue = unchecked((int)0xFF18D7F7);
            state.runnerBodyType = "sprinter";
            AddInventory(state, "kit_pro_circuit", 1);
            return "Pro Circuit kit purchased and equipped.\nCoins spent: 35.";
        }

        if (state.coins >= 28 && !HasInventory(state, "style_ponytail"))
        {
            state.coins -= 28;
            state.runnerHairStyle = "ponytail";
            state.runnerGender = "female";
            state.runnerHairColorValue = unchecked((int)0xFF33261C);
            AddInventory(state, "style_ponytail", 1);
            return "Elite ponytail style unlocked.\nFemale athlete presentation equipped.";
        }

        if (state.coins >= 32 && !HasInventory(state, "spikes_nitro_white"))
        {
            state.coins -= 32;
            state.runnerSpikeColorValue = unchecked((int)0xFFF6F8FC);
            state.reaction = Mathf.Clamp(state.reaction + 1, 1, 100);
            AddInventory(state, "spikes_nitro_white", 1);
            return "Nitro spikes equipped.\nReaction feel sharpened for the next start.";
        }

        if (state.coins >= 46 && !HasInventory(state, "kit_midnight_flux"))
        {
            state.coins -= 46;
            state.runnerKitKey = "midnight_flux";
            state.runnerKitColorValue = unchecked((int)0xFF223348);
            state.runnerHairStyle = "buzz";
            state.runnerBodyType = "sprinter";
            AddInventory(state, "kit_midnight_flux", 1);
            return "Midnight Flux race skin equipped.\nPower silhouette unlocked for explosive events.";
        }

        if (state.coins >= 52 && !HasInventory(state, "kit_sunrise_stride"))
        {
            state.coins -= 52;
            state.runnerKitKey = "sunrise_stride";
            state.runnerKitColorValue = unchecked((int)0xFFF26C3D);
            state.runnerHairStyle = "braid";
            state.runnerGender = "female";
            state.runnerBodyType = "middle_distance";
            state.runnerHeightScale = 0.98f;
            AddInventory(state, "kit_sunrise_stride", 1);
            return "Sunrise Stride skin equipped.\nMiddle-distance female presentation unlocked.";
        }

        if (state.prestige >= 3 && state.sponsorLevel < 1)
        {
            state.sponsorLevel = 1;
            AddInventory(state, "sponsor_local_deal", 1);
            return "Local sponsor deal signed.\nFuture race rewards now pay a sponsor bonus.";
        }

        if (state.fans >= 500 && state.sponsorLevel < 2)
        {
            state.sponsorLevel = 2;
            AddInventory(state, "sponsor_national_deal", 1);
            return "National sponsor deal signed.\nRace rewards and performance support improved.";
        }

        if (state.fans >= 1500 && state.prestige >= 12 && state.sponsorLevel < 3)
        {
            state.sponsorLevel = 3;
            AddInventory(state, "sponsor_world_deal", 1);
            AddInventory(state, "kit_world_elite", 1);
            state.runnerKitKey = "world_elite";
            state.runnerKitColorValue = unchecked((int)0xFF0EB8D8);
            state.runnerSpikeColorValue = unchecked((int)0xFFFFD65C);
            state.runnerHairStyle = "short";
            state.runnerBodyType = "sprinter";
            return "World sponsor deal signed.\nWorld Elite kit unlocked with a race-day performance boost.";
        }

        SponsorContractService.EnsureBestAvailableContract(state);
        CyclePreviewAppearance(state);
        return $"Preview loadout rotated.\nCurrent contract: {Fallback(state.currentContractId, "none")}.\nShop now supports kits, spikes and appearance styles for both athlete variants.";
    }

    private static void CyclePreviewAppearance(WorldGameState state)
    {
        if (state == null)
        {
            return;
        }

        var nextFemale = !string.Equals(state.runnerGender, "female", System.StringComparison.OrdinalIgnoreCase);
        state.runnerGender = nextFemale ? "female" : "male";
        state.runnerHairStyle = nextFemale ? "ponytail" : "short";
        state.runnerBodyType = nextFemale ? "middle_distance" : "sprinter";
        state.runnerHeightScale = nextFemale ? 0.97f : 1.03f;
        state.runnerKitKey = nextFemale ? "sunrise_stride_preview" : "midnight_flux_preview";
        state.runnerKitColorValue = nextFemale ? unchecked((int)0xFFF26C3D) : unchecked((int)0xFF223348);
        state.runnerSpikeColorValue = nextFemale ? unchecked((int)0xFFF4F6FA) : unchecked((int)0xFFFFD65C);
        state.runnerSkinToneIndex = (state.runnerSkinToneIndex + 1) % 5;
        state.runnerBibNumber = state.runnerBibNumber >= 880 ? 214 : state.runnerBibNumber + 73;

        // Migrate hurdle focus events when switching gender:
        // "110m Hurdles" is a men's-only event; female athletes compete in "100m Hurdles".
        if (nextFemale && string.Equals(state.focusEvent, "110m Hurdles", System.StringComparison.OrdinalIgnoreCase))
            state.focusEvent = "100m Hurdles";
        // When switching back to male, redirect "100m Hurdles" → "110m Hurdles".
        else if (!nextFemale && string.Equals(state.focusEvent, "100m Hurdles", System.StringComparison.OrdinalIgnoreCase))
            state.focusEvent = "110m Hurdles";
    }

    private static string ApplyMuseumReward(WorldGameState state)
    {
        // Prestige and fan gain scale with accomplishments — more wins = better PR boost.
        int prestigeGain = 2 + (state.raceWins / 5) + (state.goldMedals / 3);
        int fanGain      = 25 + state.raceWins * 3 + state.podiumFinishes * 2;

        // Cap gains to prevent runaway from farming.
        prestigeGain = Mathf.Min(prestigeGain, 12);
        fanGain      = Mathf.Min(fanGain,       300);

        state.prestige = Mathf.Clamp(state.prestige + prestigeGain, 0, 9999);
        state.fans     = Mathf.Clamp(state.fans     + fanGain,      0, 999999);

        string extras = string.Empty;
        if (state.prestige >= 6 && state.stadiumTier < 2)
        {
            state.stadiumTier = 2;
            AddInventory(state, "stadium_national_tier", 1);
            extras = "\n🏟 National stadium tier unlocked!";
        }
        else if (state.prestige >= 14 && state.stadiumTier < 3)
        {
            state.stadiumTier = 3;
            AddInventory(state, "stadium_world_tier", 1);
            extras = "\n🌍 World stadium tier unlocked!";
        }

        return $"Legacy tour complete. +{prestigeGain} prestige  +{fanGain} fans.{extras}\nPrestige: {state.prestige} | Fans: {state.fans}.";
    }

    private static string ApplyGymSession(WorldGameState state)
    {
        CareerProgressionService.ApplyWeeklyTraining(state, "gym");
        var cost = 10 + state.gymLevel * 6;
        if (state.energy < 12)
        {
            return "Gym session skipped. Energy is too low; recover first.";
        }

        float equipProtectGym = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state).injuryProtect;
        state.energy = Mathf.Clamp(state.energy - 12, 0, 100);
        // Award XP to speed and strength (gym sessions build power output, not frozen legacy stats).
        // gymLevel increases the XP multiplier so upgrading the gym is meaningful.
        float gymIntensity = Mathf.Clamp(0.75f + state.gymLevel * 0.04f, 0.75f, 1.05f);
        AthleteXPService.ApplyTrainingXP(state, "strength", gymIntensity);
        AthleteXPService.ApplyTrainingXP(state, "speed",    gymIntensity * 0.6f);
        // Equipment protection reduces injury risk accumulation from hard gym sessions.
        int riskIncrease = Mathf.Max(0, 2 - Mathf.RoundToInt(equipProtectGym * 10f));
        state.injuryRisk = Mathf.Clamp(state.injuryRisk + riskIncrease, 0, 100);
        int newStrLv = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength);
        int newSpLv  = AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed);
        if (state.coins >= cost && state.gymLevel < 8)
        {
            state.coins -= cost;
            state.gymLevel++;
            return $"Power block complete. Gym upgraded to L{state.gymLevel}.\nStrength Lv{newStrLv}/100 | Speed Lv{newSpLv}/100 | Energy -12.";
        }

        return $"Power block complete.\nStrength Lv{newStrLv}/100 | Speed Lv{newSpLv}/100 | Energy -12.\nSave {cost} coins to upgrade the gym.";
    }

    private static string ApplyRecoverySession(WorldGameState state)
    {
        // Equipment injury protection improves each recovery session.
        float equipProtect = RunCyra.Career.EquipmentStatService.GetEquipmentStats(state).injuryProtect;

        // Base gains, scaled by recovery facility level, equipment, and the recovery stat (upgraded in talent tree).
        float recoveryBonusFactor = 0.5f + (state.recovery + AthleteXPService.GetRecoveryTalentBonus(state)) / 100f; // ranges from 1.0 at default 50 up to 1.5 at max 100
        int energyGain    = Mathf.RoundToInt((18 + state.recoveryLevel * 2 + Mathf.RoundToInt(equipProtect * 10f)) * recoveryBonusFactor);
        int recoveryGain  = 5  + state.recoveryLevel;
        int riskReduction = Mathf.RoundToInt((8  + state.recoveryLevel + Mathf.RoundToInt(equipProtect * 20f)) * recoveryBonusFactor);

        state.energy    = Mathf.Clamp(state.energy    + energyGain,    0, 100);
        state.recovery  = Mathf.Clamp(state.recovery  + recoveryGain,  1, 100);
        state.injuryRisk = Mathf.Clamp(state.injuryRisk - riskReduction, 0, 100);
        state.morale    = Mathf.Clamp(state.morale + 2, 0, 100);

        // If currently injured, apply additional healing — repeated recovery sessions clear the injury.
        string injuryNote = "";
        if (!string.Equals(state.injuryStatus, "healthy", StringComparison.OrdinalIgnoreCase))
        {
            state.injuryRisk = Mathf.Clamp(state.injuryRisk - 6, 0, 100);
            if (state.injuryRisk <= 4)
            {
                state.injuryStatus = "healthy";
                injuryNote = "\n✓ Injury cleared — cleared to race.";
            }
            else
            {
                // Re-evaluate grade after risk reduction so the note shows the current grade.
                state.injuryStatus = CareerProgressionService.DetermineInjuryStatus(state.injuryRisk, state.energy);
                injuryNote = $"\nInjury ({state.injuryStatus}) healing — {Mathf.Max(1, state.injuryRisk / 6)} more sessions recommended.";
            }
        }

        CareerProgressionService.ApplyWeeklyTraining(state, "recovery");

        // Use InjuryRecoveryService.ForecastRisk for contextual coaching note.
        var forecast = RunCyra.Career.InjuryRecoveryService.ForecastRisk(state);
        string riskNote = forecast.riskPercent > 15f ? $"\nCoach note: {forecast.recommendation}" : "";

        return $"Recovery protocol complete.\nEnergy {state.energy}/100 | Endurance Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100 | Injury risk {state.injuryRisk}% ({forecast.riskLabel}){injuryNote}{riskNote}";
    }

    private static string ApplyCoachSession(WorldGameState state)
    {
        CareerProgressionService.ApplyWeeklyTraining(state, "coach");

        // Award XP to the discipline-appropriate training type.
        // coachOfficeLevel scales session intensity (higher level = more effective coaching).
        float coachIntensity = Mathf.Clamp(0.75f + state.coachOfficeLevel * 0.06f, 0.75f, 1.05f);
        string evN = (state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isLJ  = evN == "LJ" || evN == "LONG JUMP";
        bool isTJ  = evN == "TJ" || evN == "TRIPLE JUMP";
        bool isMid = evN == "800M" || evN == "1500M";

        if (isLJ || isTJ)
        {
            AthleteXPService.ApplyTrainingXP(state, "jump_drills", coachIntensity);
            state.strength = Mathf.Clamp(state.strength + 1 + state.coachOfficeLevel / 2, 1, 100);
        }
        else if (isMid)
        {
            AthleteXPService.ApplyTrainingXP(state, "endurance", coachIntensity);
        }
        else if (evN.Contains("HURD"))
        {
            // Hurdle athletes need extra technique work — above the standard coach session.
            AthleteXPService.ApplyTrainingXP(state, "technique", coachIntensity * 1.1f);
        }
        else
        {
            // Sprint athletes: balanced technique + race simulation coaching.
            AthleteXPService.ApplyTrainingXP(state, "technique", coachIntensity);
        }

        state.lastCoachTip = evN.Contains("HURD") ? "Attack the hurdle with tall hips and snap down."
            : isLJ ? "Drive the free leg high on takeoff — horizontal speed becomes vertical height."
            : isTJ ? "Maintain equal energy across all three phases; don't sacrifice the jump for hop distance."
            : isMid ? "Run economy first — relax your arms and let your cadence do the work."
            :         "Relax the shoulders before max velocity.";

        string extra = (isLJ || isTJ) ? $" | Strength Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100" : "";
        return $"Plan updated for {state.focusEvent}.\nTechnique Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique)}/100 | Mental Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus)}/100 | Load {state.trainingLoad}/100{extra}.\nCoach cue: {state.lastCoachTip}";
    }

    private static string ApplyNutritionSession(WorldGameState state)
    {
        CareerProgressionService.ApplyWeeklyTraining(state, "nutrition");
        state.energy = Mathf.Clamp(state.energy + 10 + state.nutritionCenterLevel * 2, 0, 100);
        // Award endurance XP — nutritionCenterLevel scales the intensity bonus.
        float nutIntensity = Mathf.Clamp(0.65f + state.nutritionCenterLevel * 0.08f, 0.65f, 1.0f);
        AthleteXPService.ApplyTrainingXP(state, "endurance", nutIntensity);
        state.injuryRisk = Mathf.Clamp(state.injuryRisk - 2, 0, 100);
        return $"Race fueling locked in.\nEnergy {state.energy}/100 | Endurance Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100 | Injury risk {state.injuryRisk}% | Status {state.injuryStatus}.";
    }

    private static string ApplyTravelSession(WorldGameState state)
    {
        var bookingSummary = CareerProgressionService.BookNextMeet(state);
        if (state.prestige >= 20)
        {
            state.championshipRound = Mathf.Max(state.championshipRound, 1);
        }

        return $"{bookingSummary}\nNational rank #{state.nationalRank} | World rank #{state.worldRank}.";
    }

    private static string ApplyMediaSession(WorldGameState state)
    {
        CareerProgressionService.ApplyWeeklyTraining(state, "media");
        state.fans = Mathf.Clamp(state.fans + 35 + state.mediaCenterLevel * 8, 0, 999999);
        state.prestige = Mathf.Clamp(state.prestige + (state.fans >= 500 ? 2 : 1), 0, 9999);
        state.morale = Mathf.Clamp(state.morale + 4, 0, 100);
        SponsorContractService.EnsureBestAvailableContract(state);
        return $"Media appearance completed.\nFans {state.fans} | Prestige {state.prestige} | Morale {state.morale}/100.";
    }

    private static string BuildZoneSummary(string zoneId, WorldGameState state)
    {
        if (state == null)
        {
            return string.Empty;
        }

        return zoneId switch
        {
            "lab" => $"\n\nLab L{state.labLevel} | Form {state.form}/100 | Energy {state.energy}/100\nCoach note: {Fallback(state.lastCoachTip, "Run a race to get feedback.")}",
            "shop" => $"\n\nCoins {state.coins} | Sponsor L{state.sponsorLevel} | Inventory {state.inventory.Count} items\nKit: {state.runnerKitKey}",
            "museum" => $"\n\nRecords:\n{BuildRecordsSummary(state)}\nRecent:\n{BuildRecentResultsSummary(state)}\nAchievements: {state.achievements.Count} | Medals G{state.goldMedals}/S{state.silverMedals}/B{state.bronzeMedals}",
            "gym" => $"\n\nGym L{state.gymLevel} | Speed Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Speed)}/100 | Strength Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Strength)}/100 | Injury risk {state.injuryRisk}%",
            "recovery" => $"\n\nRecovery L{state.recoveryLevel} | Energy {state.energy}/100 | Endurance Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100 | Injury risk {state.injuryRisk}%",
            "coach" => $"\n\nCoach Office L{state.coachOfficeLevel} | Technique Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Technique)}/100 | Mental Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.MentalFocus)}/100\nCue: {Fallback(state.lastCoachTip, "No current cue.")}",
            "nutrition" => $"\n\nNutrition L{state.nutritionCenterLevel} | Energy {state.energy}/100 | Endurance Lv{AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100 | Weather: {state.currentWeather}",
            "travel" => $"\n\nNext meet: {state.nextMeetId} | National rank #{state.nationalRank} | World rank #{state.worldRank}",
            "media" => $"\n\nMedia L{state.mediaCenterLevel} | Fans {state.fans} | Prestige {state.prestige} | Morale {state.morale}/100",
            _ => string.Empty,
        };
    }

    private static string BuildRecordsSummary(WorldGameState state)
    {
        if (state.personalRecords.Count == 0)
        {
            return "No official records yet.";
        }

        var summary = string.Empty;
        var count = Mathf.Min(4, state.personalRecords.Count);
        for (var i = 0; i < count; i++)
        {
            var record   = state.personalRecords[i];
            string evNPR   = (record.eventName ?? string.Empty).ToUpperInvariant();
            bool isPrField = evNPR == "LJ" || evNPR == "LONG JUMP" || evNPR == "TJ" || evNPR == "TRIPLE JUMP";
            bool isPrMid   = !isPrField && (evNPR == "800M" || evNPR == "1500M" || record.bestTime >= 60f);
            string prFmt   = CareerStatsService.FormatPB(record.eventName, record.bestTime);

            // Season best: show if different from all-time PB and set this season
            bool hasSeasonBest = record.seasonBestIn == state.season
                && record.seasonBest > 0f
                && System.Math.Abs(record.seasonBest - record.bestTime) > 0.005f;
            string sbSuffix = hasSeasonBest
                ? $" (SB {CareerStatsService.FormatPB(record.eventName, record.seasonBest)})"
                : string.Empty;

            string prLine = isPrField
                ? $"{record.eventName}: {prFmt}{sbSuffix}\n"
                : $"{record.eventName}: {prFmt}{sbSuffix}, RT {record.bestReaction:0.000}s\n";
            summary += prLine;
        }

        return summary.TrimEnd('\n');
    }

    private static string BuildRecentResultsSummary(WorldGameState state)
    {
        if (state.recentResults.Count == 0)
        {
            return "No race results yet.";
        }

        var summary = string.Empty;
        var count = Mathf.Min(4, state.recentResults.Count);
        for (var i = 0; i < count; i++)
        {
            var result   = state.recentResults[i];
            var mark     = result.personalBest ? " PR" : result.windLegal ? string.Empty : " wind";
            string evNRR = (result.eventName ?? string.Empty).ToUpperInvariant();
            string rrFmt = CareerStatsService.FormatPB(result.eventName, result.finishTime);
            summary += $"S{result.season}W{result.week} {result.eventName}: P{result.place} {rrFmt}{mark}\n";
        }

        return summary.TrimEnd('\n');
    }

    private static string Fallback(string value, string fallback)
    {
        return string.IsNullOrEmpty(value) ? fallback : value;
    }

    private static bool HasInventory(WorldGameState state, string itemId)
    {
        for (var i = 0; i < state.inventory.Count; i++)
        {
            if (state.inventory[i].itemId == itemId && state.inventory[i].quantity > 0)
            {
                return true;
            }
        }

        return false;
    }

    private static void AddInventory(WorldGameState state, string itemId, int quantity)
    {
        for (var i = 0; i < state.inventory.Count; i++)
        {
            if (state.inventory[i].itemId == itemId)
            {
                state.inventory[i].quantity += quantity;
                return;
            }
        }

        state.inventory.Add(new WorldInventoryEntry
        {
            itemId = itemId,
            quantity = quantity
        });
    }

    private void SelectBranch(string branch)
    {
        _selectedBranch = branch;
        UpdateCameraTargetForBranch();
        
        var state = WorldGameStateStore.Load();
        RefreshUi();
        BuildRuntimeZonePanel();
    }

    private void UpdateCameraTargetForBranch()
    {
        if (_selectedBranch == "sprint")
        {
            _talentCameraTargetPos = new Vector3(-4.2f, 2.4f, 3.2f);
            _talentLookTarget = new Vector3(-2.0f, 1.8f, -0.4f);
        }
        else if (_selectedBranch == "jump")
        {
            _talentCameraTargetPos = new Vector3(4.2f, 2.4f, 3.2f);
            _talentLookTarget = new Vector3(2.0f, 1.8f, -0.4f);
        }
        else // stamina
        {
            _talentCameraTargetPos = new Vector3(0f, 3.2f, 4.4f);
            _talentLookTarget = new Vector3(0f, 2.4f, 1.3f);
        }
    }

    private void BuildCoachOfficePreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "CoachPreviewPanel", new Color(0.04f, 0.06f, 0.09f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "CoachPreviewTitle", "Tactical Board", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "CoachPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Plan: {state.raceStrategy} | Persona: {state.coachPersona}";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "CoachPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("CoachPreviewStage").transform;
        stageRoot.position = new Vector3(560f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        // Tactics Board Model Root (slowly rotates)
        var boardRoot = new GameObject("TacticsBoardRoot").transform;
        boardRoot.SetParent(stageRoot, false);
        boardRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = boardRoot;

        // Whiteboard slate
        var slate = GameObject.CreatePrimitive(PrimitiveType.Cube);
        slate.name = "WhiteboardSlate";
        slate.transform.SetParent(boardRoot, false);
        slate.transform.localPosition = new Vector3(0f, 1.0f, -0.1f);
        slate.transform.localScale = new Vector3(1.6f, 1.2f, 0.08f);
        ApplyPreviewMaterial(slate.GetComponent<Renderer>(), new Color(0.08f, 0.12f, 0.16f), 0.1f, 0.8f, new Color(0.01f, 0.02f, 0.04f));
        Destroy(slate.GetComponent<Collider>());

        // Whiteboard frame/stand
        var frameLeft = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        frameLeft.name = "FrameLeft";
        frameLeft.transform.SetParent(boardRoot, false);
        frameLeft.transform.localPosition = new Vector3(-0.85f, 0.7f, -0.1f);
        frameLeft.transform.localScale = new Vector3(0.06f, 0.7f, 0.06f);
        ApplyPreviewMaterial(frameLeft.GetComponent<Renderer>(), new Color(0.3f, 0.33f, 0.36f), 0.7f, 0.5f);
        Destroy(frameLeft.GetComponent<Collider>());

        var frameRight = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        frameRight.name = "FrameRight";
        frameRight.transform.SetParent(boardRoot, false);
        frameRight.transform.localPosition = new Vector3(0.85f, 0.7f, -0.1f);
        frameRight.transform.localScale = new Vector3(0.06f, 0.7f, 0.06f);
        ApplyPreviewMaterial(frameRight.GetComponent<Renderer>(), new Color(0.3f, 0.33f, 0.36f), 0.7f, 0.5f);
        Destroy(frameRight.GetComponent<Collider>());

        // Event-specific visualizer drawn on the board pedestal
        string evN = (state.focusEvent ?? string.Empty).ToUpperInvariant();
        bool isJump = evN == "LJ" || evN == "TJ" || evN == "LONG JUMP" || evN == "TRIPLE JUMP";

        if (isJump)
        {
            // Draw approach runway (grey block)
            var runway = GameObject.CreatePrimitive(PrimitiveType.Cube);
            runway.name = "RunwayDiagram";
            runway.transform.SetParent(boardRoot, false);
            runway.transform.localPosition = new Vector3(-0.3f, 0.02f, 0f);
            runway.transform.localScale = new Vector3(0.8f, 0.02f, 0.18f);
            ApplyPreviewMaterial(runway.GetComponent<Renderer>(), new Color(0.24f, 0.26f, 0.28f), 0.1f, 0.3f);
            Destroy(runway.GetComponent<Collider>());

            // Draw takeoff board (white block)
            var boardMark = GameObject.CreatePrimitive(PrimitiveType.Cube);
            boardMark.name = "BoardDiagram";
            boardMark.transform.SetParent(boardRoot, false);
            boardMark.transform.localPosition = new Vector3(0.12f, 0.022f, 0f);
            boardMark.transform.localScale = new Vector3(0.04f, 0.02f, 0.18f);
            ApplyPreviewMaterial(boardMark.GetComponent<Renderer>(), Color.white, 0f, 0.5f, Color.white * 0.4f);
            Destroy(boardMark.GetComponent<Collider>());

            // Draw sandpit (yellow/beige block)
            var sandpit = GameObject.CreatePrimitive(PrimitiveType.Cube);
            sandpit.name = "SandpitDiagram";
            sandpit.transform.SetParent(boardRoot, false);
            sandpit.transform.localPosition = new Vector3(0.42f, 0.02f, 0f);
            sandpit.transform.localScale = new Vector3(0.5f, 0.02f, 0.22f);
            ApplyPreviewMaterial(sandpit.GetComponent<Renderer>(), new Color(0.82f, 0.72f, 0.52f), 0.05f, 0.1f);
            Destroy(sandpit.GetComponent<Collider>());

            // Draw trajectory arc using 6 spheres
            Color arcColor = new Color(0.72f, 0.52f, 0.96f);
            for (int k = 0; k < 6; k++)
            {
                float t = k / 5f;
                float x = Mathf.Lerp(0.12f, 0.55f, t);
                float y = 0.02f + 0.25f * Mathf.Sin(t * Mathf.PI);
                var dot = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                dot.name = $"TrajectoryDot_{k}";
                dot.transform.SetParent(boardRoot, false);
                dot.transform.localPosition = new Vector3(x, y, 0f);
                dot.transform.localScale = Vector3.one * 0.03f;
                ApplyPreviewMaterial(dot.GetComponent<Renderer>(), arcColor, 0f, 0.9f, arcColor * 1.5f);
                Destroy(dot.GetComponent<Collider>());
            }
        }
        else
        {
            // Draw Sprints / Run lanes (red track with white lines)
            var track = GameObject.CreatePrimitive(PrimitiveType.Cube);
            track.name = "TrackDiagram";
            track.transform.SetParent(boardRoot, false);
            track.transform.localPosition = new Vector3(0f, 0.02f, 0f);
            track.transform.localScale = new Vector3(1.1f, 0.02f, 0.42f);
            ApplyPreviewMaterial(track.GetComponent<Renderer>(), new Color(0.58f, 0.24f, 0.18f), 0.1f, 0.2f);
            Destroy(track.GetComponent<Collider>());

            // 2 white lane lines separating 3 lanes
            for (int l = 0; l < 2; l++)
            {
                float z = -0.07f + l * 0.14f;
                var line = GameObject.CreatePrimitive(PrimitiveType.Cube);
                line.name = $"LaneLine_{l}";
                line.transform.SetParent(boardRoot, false);
                line.transform.localPosition = new Vector3(0f, 0.022f, z);
                line.transform.localScale = new Vector3(1.1f, 0.02f, 0.015f);
                ApplyPreviewMaterial(line.GetComponent<Renderer>(), Color.white, 0f, 0.4f, Color.white * 0.3f);
                Destroy(line.GetComponent<Collider>());
            }

            // Draw starting blocks
            for (int l = 0; l < 3; l++)
            {
                float z = -0.14f + l * 0.14f;
                var blocks = GameObject.CreatePrimitive(PrimitiveType.Cube);
                blocks.name = $"Blocks_{l}";
                blocks.transform.SetParent(boardRoot, false);
                blocks.transform.localPosition = new Vector3(-0.45f, 0.025f, z);
                blocks.transform.localScale = new Vector3(0.04f, 0.03f, 0.06f);
                ApplyPreviewMaterial(blocks.GetComponent<Renderer>(), new Color(0.2f, 0.22f, 0.24f), 0.8f, 0.4f);
                Destroy(blocks.GetComponent<Collider>());

                float progressX = -0.4f + 0.7f * (0.3f + 0.3f * l);
                var runner = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                runner.name = $"RunnerDot_{l}";
                runner.transform.SetParent(boardRoot, false);
                runner.transform.localPosition = new Vector3(progressX, 0.04f, z);
                runner.transform.localScale = Vector3.one * 0.05f;
                Color rCol = l == 1 ? new Color(0.20f, 0.72f, 0.96f) : new Color(0.85f, 0.44f, 0.18f);
                ApplyPreviewMaterial(runner.GetComponent<Renderer>(), rCol, 0.1f, 0.8f, rCol * 1.5f);
                Destroy(runner.GetComponent<Collider>());
            }
        }

        var cameraRoot = new GameObject("CoachPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.45f, 2.7f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 1.15f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 34f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildTalentTreePreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "TalentPreviewPanel", new Color(0.04f, 0.06f, 0.10f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "TalentPreviewTitle", "Skill Constellations", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "TalentPreviewImageFrame", new Color(0.02f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "TalentPreviewCaption", $"Talent Points: {state.talentPoints}", 18, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("TalentPreviewStage").transform;
        stageRoot.position = new Vector3(530f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        // Holographic scanner disk at the pedestal base
        var scannerDisk = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        scannerDisk.name = "ScannerDisk";
        scannerDisk.transform.SetParent(stageRoot, false);
        scannerDisk.transform.localPosition = new Vector3(0f, 0.9f, 0.5f);
        scannerDisk.transform.localScale = new Vector3(3f, 0.02f, 3f);
        ApplyPreviewMaterial(scannerDisk.GetComponent<Renderer>(), new Color(0.08f, 0.82f, 0.98f, 0.35f), 0f, 0.9f, new Color(0.02f, 0.24f, 0.34f) * 1.5f);
        Destroy(scannerDisk.GetComponent<Collider>());

        // 4 vertical coordinate data pillars
        Vector3[] pillarOffsets = {
            new Vector3(-1.5f, 0f, -0.5f),
            new Vector3(1.5f, 0f, -0.5f),
            new Vector3(1.5f, 0f, 1.5f),
            new Vector3(-1.5f, 0f, 1.5f)
        };
        for (int p = 0; p < 4; p++)
        {
            var pillar = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            pillar.name = $"DataPillar_{p}";
            pillar.transform.SetParent(stageRoot, false);
            pillar.transform.localPosition = new Vector3(pillarOffsets[p].x, 2.4f, pillarOffsets[p].z);
            pillar.transform.localScale = new Vector3(0.015f, 1.5f, 0.015f); // 3.0m height
            ApplyPreviewMaterial(pillar.GetComponent<Renderer>(), new Color(0.15f, 0.2f, 0.25f, 0.5f), 0.1f, 0.5f);
            Destroy(pillar.GetComponent<Collider>());

            // Floating data point on pillar
            var dataPt = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            dataPt.name = $"PillarGlow_{p}";
            dataPt.transform.SetParent(pillar.transform, false);
            dataPt.transform.localPosition = Vector3.zero;
            dataPt.transform.localScale = new Vector3(5f, 0.05f, 5f);
            Color ptCol = new Color(0.20f, 0.72f, 0.96f);
            ApplyPreviewMaterial(dataPt.GetComponent<Renderer>(), ptCol, 0f, 0.9f, ptCol * 2.0f);
            Destroy(dataPt.GetComponent<Collider>());
        }

        // Scanner sweep ring
        var scannerRing = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        scannerRing.name = "ScannerRing";
        scannerRing.transform.SetParent(stageRoot, false);
        scannerRing.transform.localPosition = new Vector3(0f, 1.0f, 0.5f);
        scannerRing.transform.localScale = new Vector3(4.5f, 0.01f, 4.5f);
        ApplyPreviewMaterial(scannerRing.GetComponent<Renderer>(), new Color(0.08f, 0.82f, 0.98f, 0.4f), 0f, 0.9f, new Color(0.02f, 0.24f, 0.34f) * 2f);
        Destroy(scannerRing.GetComponent<Collider>());

        RebuildTalentTreeGraphics(state);
        UpdateCameraTargetForBranch();

        var cameraRoot = new GameObject("TalentPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + _talentCameraTargetPos;
        cameraRoot.LookAt(stageRoot.position + _talentLookTarget);
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 32f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void RebuildTalentTreeGraphics(WorldGameState state)
    {
        Transform treeContainer = _previewWorldRoot.Find("TreeGraphicsContainer");
        if (treeContainer != null)
        {
            Destroy(treeContainer.gameObject);
        }

        var containerGo = new GameObject("TreeGraphicsContainer");
        containerGo.transform.SetParent(_previewWorldRoot, false);
        treeContainer = containerGo.transform;

        // Cosmic StarGrid background stars
        var starGridGo = new GameObject("StarGrid");
        starGridGo.transform.SetParent(treeContainer, false);
        for (int s = 0; s < 45; s++)
        {
            var star = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            star.name = $"Star_{s}";
            star.transform.SetParent(starGridGo.transform, false);
            
            float x = UnityEngine.Random.Range(-5f, 5f);
            float y = UnityEngine.Random.Range(0.5f, 4.5f);
            float z = UnityEngine.Random.Range(-2f, 3f);
            star.transform.localPosition = new Vector3(x, y, z);
            star.transform.localScale = Vector3.one * UnityEngine.Random.Range(0.015f, 0.035f);
            
            Color starColor = UnityEngine.Random.Range(0f, 1f) > 0.3f 
                ? new Color(0.8f, 0.92f, 1f, 0.6f) 
                : new Color(1f, 0.95f, 0.8f, 0.6f);
            
            ApplyPreviewMaterial(star.GetComponent<Renderer>(), starColor, 0f, 0.1f, starColor * 0.3f);
            Destroy(star.GetComponent<Collider>());
        }

        for (int i = 0; i < TalentNodes.Length; i++)
        {
            var node = TalentNodes[i];
            bool isUnlocked = state.unlockedTalents.Contains(node.id);
            bool isNextInBranch = TryGetNextLockedNode(state, node.branch, out var nextNode) && nextNode.id == node.id;

            var sphere = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            sphere.name = $"Node_{node.id}";
            sphere.transform.SetParent(treeContainer, false);
            sphere.transform.localPosition = node.position;
            sphere.transform.localScale = (isUnlocked ? 0.18f : isNextInBranch ? 0.15f : 0.12f) * Vector3.one;

            Color nodeColor;
            Color emissionColor = Color.clear;
            
            if (isUnlocked)
            {
                nodeColor = node.branch switch
                {
                    "sprint" => new Color(0.20f, 0.72f, 0.96f),
                    "jump" => new Color(0.72f, 0.52f, 0.96f),
                    _ => new Color(0.28f, 0.84f, 0.54f)
                };
                emissionColor = nodeColor * 1.5f;
            }
            else if (isNextInBranch)
            {
                nodeColor = new Color(0.96f, 0.68f, 0.18f);
                emissionColor = nodeColor * 0.4f;
            }
            else
            {
                nodeColor = new Color(0.25f, 0.28f, 0.32f);
            }

            ApplyPreviewMaterial(sphere.GetComponent<Renderer>(), nodeColor, isUnlocked ? 0.8f : 0.2f, isUnlocked ? 0.9f : 0.4f, emissionColor);
            Destroy(sphere.GetComponent<Collider>());

            // Orbiting satellites for unlocked or next-in-branch nodes
            if (isUnlocked || isNextInBranch)
            {
                Color satColor = isNextInBranch ? new Color(0.96f, 0.68f, 0.18f) : nodeColor;
                
                // OrbitSat 0: XZ plane
                var sat0 = GameObject.CreatePrimitive(PrimitiveType.Cube);
                sat0.name = $"OrbitSat_0_{i}";
                sat0.transform.SetParent(sphere.transform, false);
                sat0.transform.localScale = Vector3.one * 0.18f;
                ApplyPreviewMaterial(sat0.GetComponent<Renderer>(), satColor, 0.5f, 0.8f, satColor * 1.5f);
                Destroy(sat0.GetComponent<Collider>());
                
                var trail0 = sat0.AddComponent<TrailRenderer>();
                trail0.time = 0.4f;
                trail0.startWidth = 0.02f;
                trail0.endWidth = 0.00f;
                trail0.minVertexDistance = 0.01f;
                trail0.startColor = satColor;
                trail0.endColor = new Color(satColor.r, satColor.g, satColor.b, 0f);
                trail0.material = sat0.GetComponent<Renderer>().material;

                // OrbitSat 1: YZ plane
                var sat1 = GameObject.CreatePrimitive(PrimitiveType.Sphere);
                sat1.name = $"OrbitSat_1_{i}";
                sat1.transform.SetParent(sphere.transform, false);
                sat1.transform.localScale = Vector3.one * 0.15f;
                ApplyPreviewMaterial(sat1.GetComponent<Renderer>(), satColor, 0.5f, 0.8f, satColor * 1.5f);
                Destroy(sat1.GetComponent<Collider>());
                
                var trail1 = sat1.AddComponent<TrailRenderer>();
                trail1.time = 0.4f;
                trail1.startWidth = 0.02f;
                trail1.endWidth = 0.00f;
                trail1.minVertexDistance = 0.01f;
                trail1.startColor = satColor;
                trail1.endColor = new Color(satColor.r, satColor.g, satColor.b, 0f);
                trail1.material = sat1.GetComponent<Renderer>().material;
            }

            if (node.level > 1)
            {
                Talent3DNode prevNode = default;
                bool foundPrev = false;
                for (int j = 0; j < TalentNodes.Length; j++)
                {
                    if (TalentNodes[j].branch == node.branch && TalentNodes[j].level == node.level - 1)
                    {
                        prevNode = TalentNodes[j];
                        foundPrev = true;
                        break;
                    }
                }
                if (foundPrev)
                {
                    bool prevUnlocked = state.unlockedTalents.Contains(prevNode.id);
                    bool connActive = isUnlocked && prevUnlocked;
                    Color lineColor = connActive ? nodeColor : new Color(0.12f, 0.15f, 0.18f);
                    float lineThickness = connActive ? 0.04f : 0.015f;
                    string connName = connActive ? $"Connector_Active_{node.branch}_{node.id}" : $"Connector_Inactive_{node.branch}_{node.id}";
                    CreateConnector(treeContainer, prevNode.position, node.position, lineColor, lineThickness, connName);
                }
            }
        }
    }

    private void CreateConnector(Transform parent, Vector3 p1, Vector3 p2, Color color, float thickness, string connectorName)
    {
        var cylinder = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        cylinder.name = connectorName;
        cylinder.transform.SetParent(parent, false);

        Vector3 direction = p2 - p1;
        float length = direction.magnitude;
        Vector3 position = p1 + direction * 0.5f;

        cylinder.transform.localPosition = position;
        cylinder.transform.localScale = new Vector3(thickness, length * 0.5f, thickness);
        cylinder.transform.localRotation = Quaternion.FromToRotation(Vector3.up, direction);

        ApplyPreviewMaterial(cylinder.GetComponent<Renderer>(), color, 0.1f, 0.5f, color * 0.5f);
        Destroy(cylinder.GetComponent<Collider>());
    }

    private void TriggerUnlockEffect(Vector3 localPosition)
    {
        if (_previewWorldRoot == null) return;

        if (_unlockEffectGo != null)
        {
            Destroy(_unlockEffectGo);
        }

        _unlockEffectGo = new GameObject("UnlockEffect");
        _unlockEffectGo.transform.SetParent(_previewWorldRoot, false);
        _unlockEffectGo.transform.localPosition = localPosition;

        // Shockwave 0 (Golden)
        var sphere0 = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        sphere0.name = "ShockwaveSphere_0";
        sphere0.transform.SetParent(_unlockEffectGo.transform, false);
        sphere0.transform.localScale = Vector3.zero;
        ApplyPreviewMaterial(sphere0.GetComponent<Renderer>(), new Color(1f, 0.85f, 0.4f, 0.5f), 0.2f, 0.9f, new Color(1f, 0.8f, 0.2f) * 2f);
        Destroy(sphere0.GetComponent<Collider>());

        // Shockwave 1 (White-hot)
        var sphere1 = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        sphere1.name = "ShockwaveSphere_1";
        sphere1.transform.SetParent(_unlockEffectGo.transform, false);
        sphere1.transform.localScale = Vector3.zero;
        ApplyPreviewMaterial(sphere1.GetComponent<Renderer>(), new Color(1f, 1f, 1f, 0.6f), 0.1f, 0.95f, Color.white * 3f);
        Destroy(sphere1.GetComponent<Collider>());

        // Shockwave 2 (Branch-colored)
        var sphere2 = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        sphere2.name = "ShockwaveSphere_2";
        sphere2.transform.SetParent(_unlockEffectGo.transform, false);
        sphere2.transform.localScale = Vector3.zero;
        Color branchCol = _selectedBranch switch
        {
            "sprint" => new Color(0.20f, 0.72f, 0.96f),
            "jump" => new Color(0.72f, 0.52f, 0.96f),
            _ => new Color(0.28f, 0.84f, 0.54f)
        };
        ApplyPreviewMaterial(sphere2.GetComponent<Renderer>(), new Color(branchCol.r, branchCol.g, branchCol.b, 0.4f), 0.2f, 0.9f, branchCol * 2f);
        Destroy(sphere2.GetComponent<Collider>());

        // 12 Shard Particles
        for (int s = 0; s < 12; s++)
        {
            var shard = GameObject.CreatePrimitive(PrimitiveType.Cube);
            shard.name = $"Shard_{s}";
            shard.transform.SetParent(_unlockEffectGo.transform, false);
            shard.transform.localPosition = Vector3.zero;
            shard.transform.localScale = Vector3.one * 0.05f;
            
            // Random orientation
            shard.transform.localRotation = UnityEngine.Random.rotationUniform;
            
            ApplyPreviewMaterial(shard.GetComponent<Renderer>(), new Color(1f, 0.85f, 0.3f), 0.5f, 0.8f, new Color(1f, 0.8f, 0.2f) * 2f);
            Destroy(shard.GetComponent<Collider>());
        }

        var lightGo = new GameObject("FlashLight");
        lightGo.transform.SetParent(_unlockEffectGo.transform, false);
        var light = lightGo.AddComponent<Light>();
        light.type = LightType.Point;
        light.color = new Color(1f, 0.9f, 0.6f);
        light.intensity = 18f;
        light.range = 4f;

        _unlockEffectTime = 0f;
        _cameraShake = 0.25f;
    }

    private void BuildGymPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "GymPreviewPanel", new Color(0.04f, 0.05f, 0.08f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "GymPreviewTitle", "Strength Training", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "GymPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Gym Level: {state.gymLevel} | Load: {state.trainingLoad}%";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "GymPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("GymPreviewStage").transform;
        stageRoot.position = new Vector3(570f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        var gymRoot = new GameObject("GymModelRoot").transform;
        gymRoot.SetParent(stageRoot, false);
        gymRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = gymRoot;

        var pLeft = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        pLeft.name = "PillarLeft";
        pLeft.transform.SetParent(gymRoot, false);
        pLeft.transform.localPosition = new Vector3(-0.45f, 0.7f, 0f);
        pLeft.transform.localScale = new Vector3(0.08f, 0.7f, 0.08f);
        ApplyPreviewMaterial(pLeft.GetComponent<Renderer>(), new Color(0.18f, 0.20f, 0.22f), 0.3f, 0.4f);
        Destroy(pLeft.GetComponent<Collider>());

        var pRight = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        pRight.name = "PillarRight";
        pRight.transform.SetParent(gymRoot, false);
        pRight.transform.localPosition = new Vector3(0.45f, 0.7f, 0f);
        pRight.transform.localScale = new Vector3(0.08f, 0.7f, 0.08f);
        ApplyPreviewMaterial(pRight.GetComponent<Renderer>(), new Color(0.18f, 0.20f, 0.22f), 0.3f, 0.4f);
        Destroy(pRight.GetComponent<Collider>());

        var bar = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        bar.name = "BarbellBar";
        bar.transform.SetParent(gymRoot, false);
        bar.transform.localPosition = new Vector3(0f, 0.85f, 0f);
        bar.transform.localScale = new Vector3(0.03f, 0.85f, 0.03f);
        bar.transform.localRotation = Quaternion.Euler(0f, 0f, 90f);
        ApplyPreviewMaterial(bar.GetComponent<Renderer>(), new Color(0.7f, 0.72f, 0.75f), 0.8f, 0.7f);
        Destroy(bar.GetComponent<Collider>());

        Color plateColor = new Color(0.85f, 0.15f, 0.15f);
        float[] plateOffsets = { -0.7f, -0.62f, 0.62f, 0.7f };
        for (int w = 0; w < 4; w++)
        {
            var plate = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            plate.name = $"Plate_{w}";
            plate.transform.SetParent(gymRoot, false);
            plate.transform.localPosition = new Vector3(plateOffsets[w], 0.85f, 0f);
            plate.transform.localScale = new Vector3(0.24f, 0.025f, 0.24f);
            plate.transform.localRotation = Quaternion.Euler(0f, 0f, 90f);
            ApplyPreviewMaterial(plate.GetComponent<Renderer>(), plateColor, 0.2f, 0.5f);
            Destroy(plate.GetComponent<Collider>());
        }

        var cameraRoot = new GameObject("GymPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.4f, 2.9f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 0.9f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 33f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildRecoveryPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "RecoveryPreviewPanel", new Color(0.04f, 0.05f, 0.08f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "RecoveryPreviewTitle", "Cryo Pod", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "RecoveryPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Recovery Level: {state.recoveryLevel} | Energy: {state.energy}/100";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "RecoveryPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("RecoveryPreviewStage").transform;
        stageRoot.position = new Vector3(580f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        var recRoot = new GameObject("RecoveryModelRoot").transform;
        recRoot.SetParent(stageRoot, false);
        recRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = recRoot;

        var pBase = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        pBase.name = "PodBase";
        pBase.transform.SetParent(recRoot, false);
        pBase.transform.localPosition = new Vector3(0f, 0.1f, 0f);
        pBase.transform.localScale = new Vector3(0.8f, 0.05f, 0.8f);
        ApplyPreviewMaterial(pBase.GetComponent<Renderer>(), new Color(0.35f, 0.38f, 0.42f), 0.6f, 0.5f);
        Destroy(pBase.GetComponent<Collider>());

        var pLid = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        pLid.name = "PodLid";
        pLid.transform.SetParent(recRoot, false);
        pLid.transform.localPosition = new Vector3(0f, 1.55f, 0f);
        pLid.transform.localScale = new Vector3(0.8f, 0.2f, 0.8f);
        ApplyPreviewMaterial(pLid.GetComponent<Renderer>(), new Color(0.35f, 0.38f, 0.42f), 0.6f, 0.5f);
        Destroy(pLid.GetComponent<Collider>());

        var pGlass = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        pGlass.name = "PodGlass";
        pGlass.transform.SetParent(recRoot, false);
        pGlass.transform.localPosition = new Vector3(0f, 0.8f, 0f);
        pGlass.transform.localScale = new Vector3(0.7f, 0.7f, 0.7f);
        ApplyPreviewMaterial(pGlass.GetComponent<Renderer>(), new Color(0.15f, 0.75f, 1f, 0.25f), 0.1f, 0.95f, new Color(0.02f, 0.22f, 0.35f));
        Destroy(pGlass.GetComponent<Collider>());

        for (int b = 0; b < 6; b++)
        {
            var bubble = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            bubble.name = $"CryoBubble_{b}";
            bubble.transform.SetParent(recRoot, false);
            
            float x = UnityEngine.Random.Range(-0.2f, 0.2f);
            float y = UnityEngine.Random.Range(0.2f, 1.4f);
            float z = UnityEngine.Random.Range(-0.2f, 0.2f);
            bubble.transform.localPosition = new Vector3(x, y, z);
            bubble.transform.localScale = Vector3.one * UnityEngine.Random.Range(0.03f, 0.06f);
            
            Color bubCol = new Color(0.5f, 0.9f, 1f, 0.6f);
            ApplyPreviewMaterial(bubble.GetComponent<Renderer>(), bubCol, 0f, 0.9f, bubCol * 1.5f);
            Destroy(bubble.GetComponent<Collider>());
        }

        var cameraRoot = new GameObject("RecoveryPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.4f, 3.1f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 0.9f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 33f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildNutritionPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "NutritionPreviewPanel", new Color(0.04f, 0.05f, 0.08f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "NutritionPreviewTitle", "Metabolic DNA", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "NutritionPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Fueling level: {state.nutritionCenterLevel} | Endurance: {AthleteXPService.CurrentStatLevel(state, AthleteXPService.Stat.Endurance)}/100";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "NutritionPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("NutritionPreviewStage").transform;
        stageRoot.position = new Vector3(590f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        var nutRoot = new GameObject("NutritionModelRoot").transform;
        nutRoot.SetParent(stageRoot, false);
        nutRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = nutRoot;

        var can = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        can.name = "FuelCanister";
        can.transform.SetParent(nutRoot, false);
        can.transform.localPosition = new Vector3(0f, 0.7f, 0f);
        can.transform.localScale = new Vector3(0.32f, 0.35f, 0.32f);
        Color fuelCol = new Color(0.2f, 0.88f, 0.3f);
        ApplyPreviewMaterial(can.GetComponent<Renderer>(), fuelCol, 0.1f, 0.8f, fuelCol * 1.5f);
        Destroy(can.GetComponent<Collider>());

        var dnaContainer = new GameObject("DnaHelix").transform;
        dnaContainer.SetParent(nutRoot, false);

        int pointsCount = 10;
        float radius = 0.45f;
        Color c1 = new Color(0.20f, 0.72f, 0.96f);
        Color c2 = new Color(0.28f, 0.84f, 0.54f);
        
        for (int h = 0; h < pointsCount; h++)
        {
            float angle = h * 0.7f;
            float y = 0.15f + h * 0.12f;
            
            Vector3 posA = new Vector3(Mathf.Cos(angle) * radius, y, Mathf.Sin(angle) * radius);
            var sphereA = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            sphereA.name = $"DnaSph_A_{h}";
            sphereA.transform.SetParent(dnaContainer, false);
            sphereA.transform.localPosition = posA;
            sphereA.transform.localScale = Vector3.one * 0.06f;
            ApplyPreviewMaterial(sphereA.GetComponent<Renderer>(), c1, 0f, 0.9f, c1 * 1.5f);
            Destroy(sphereA.GetComponent<Collider>());

            Vector3 posB = new Vector3(-Mathf.Cos(angle) * radius, y, -Mathf.Sin(angle) * radius);
            var sphereB = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            sphereB.name = $"DnaSph_B_{h}";
            sphereB.transform.SetParent(dnaContainer, false);
            sphereB.transform.localPosition = posB;
            sphereB.transform.localScale = Vector3.one * 0.06f;
            ApplyPreviewMaterial(sphereB.GetComponent<Renderer>(), c2, 0f, 0.9f, c2 * 1.5f);
            Destroy(sphereB.GetComponent<Collider>());

            var link = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            link.name = $"DnaLink_{h}";
            link.transform.SetParent(dnaContainer, false);
            
            Vector3 direction = posB - posA;
            float len = direction.magnitude;
            link.transform.localPosition = posA + direction * 0.5f;
            link.transform.localScale = new Vector3(0.012f, len * 0.5f, 0.012f);
            link.transform.localRotation = Quaternion.FromToRotation(Vector3.up, direction);
            ApplyPreviewMaterial(link.GetComponent<Renderer>(), new Color(0.35f, 0.38f, 0.42f), 0.3f, 0.5f);
            Destroy(link.GetComponent<Collider>());
        }

        var cameraRoot = new GameObject("NutritionPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.4f, 2.9f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 0.9f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 33f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildTravelPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "TravelPreviewPanel", new Color(0.04f, 0.05f, 0.08f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "TravelPreviewTitle", "Destination Globe", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "TravelPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Prestige: {state.prestige} | Next: {FormatMeet(state.nextMeetId)}";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "TravelPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("TravelPreviewStage").transform;
        stageRoot.position = new Vector3(600f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        var travelRoot = new GameObject("TravelModelRoot").transform;
        travelRoot.SetParent(stageRoot, false);
        travelRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = travelRoot;

        var globe = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        globe.name = "WorldGlobe";
        globe.transform.SetParent(travelRoot, false);
        globe.transform.localPosition = new Vector3(0f, 0.85f, 0f);
        globe.transform.localScale = Vector3.one * 1.15f;
        ApplyPreviewMaterial(globe.GetComponent<Renderer>(), new Color(0.05f, 0.16f, 0.36f), 0.1f, 0.8f, new Color(0.01f, 0.05f, 0.15f));
        Destroy(globe.GetComponent<Collider>());

        Vector3[] pinDirs = {
            new Vector3(0.35f, 0.82f, 0.45f).normalized,
            new Vector3(-0.65f, 0.55f, 0.52f).normalized,
            new Vector3(0.12f, 0.32f, -0.94f).normalized,
            new Vector3(-0.45f, 0.78f, -0.42f).normalized
        };
        Color[] pinColors = {
            new Color(0.96f, 0.68f, 0.18f),
            new Color(0.20f, 0.72f, 0.96f),
            new Color(0.72f, 0.52f, 0.96f),
            new Color(0.96f, 0.38f, 0.28f)
        };

        for (int p = 0; p < 4; p++)
        {
            var pin = GameObject.CreatePrimitive(PrimitiveType.Sphere);
            pin.name = $"DestinationPin_{p}";
            pin.transform.SetParent(globe.transform, false);
            pin.transform.localPosition = pinDirs[p] * 0.52f;
            pin.transform.localScale = Vector3.one * 0.08f;
            ApplyPreviewMaterial(pin.GetComponent<Renderer>(), pinColors[p], 0.1f, 0.9f, pinColors[p] * 1.5f);
            Destroy(pin.GetComponent<Collider>());
        }

        var cameraRoot = new GameObject("TravelPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.4f, 2.9f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 0.9f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 33f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void BuildMediaPreview(Transform canvasRoot, WorldGameState state)
    {
        CleanupPreviewStage();

        var viewportPanel = RuntimeUiFactory.CreatePanel(canvasRoot, "MediaPreviewPanel", new Color(0.04f, 0.05f, 0.08f, 0.88f));
        _previewStageRoot = viewportPanel.transform;
        var panelRect = viewportPanel.rectTransform;
        panelRect.anchorMin = new Vector2(0.67f, 0.67f);
        panelRect.anchorMax = new Vector2(0.95f, 0.93f);
        panelRect.offsetMin = Vector2.zero;
        panelRect.offsetMax = Vector2.zero;

        var title = RuntimeUiFactory.CreateText(viewportPanel.transform, "MediaPreviewTitle", "Satellite Dish", 22, TextAnchor.UpperLeft);
        RuntimeUiFactory.Stretch(title.rectTransform, 16f, 16f, 14f, 212f);

        var imageRoot = RuntimeUiFactory.CreatePanel(viewportPanel.transform, "MediaPreviewImageFrame", new Color(0.01f, 0.02f, 0.04f, 0.96f));
        var imageRect = imageRoot.rectTransform;
        imageRect.anchorMin = new Vector2(0.08f, 0.24f);
        imageRect.anchorMax = new Vector2(0.92f, 0.82f);
        imageRect.offsetMin = Vector2.zero;
        imageRect.offsetMax = Vector2.zero;

        _previewImage = imageRoot.gameObject.AddComponent<RawImage>();
        _previewTexture = new RenderTexture(512, 512, 16, RenderTextureFormat.ARGB32);
        _previewTexture.Create();
        _previewImage.texture = _previewTexture;
        _previewImage.color = Color.white;

        string advice = $"Fans: {state.fans} | Prestige: {state.prestige} | Morale: {state.morale}%";
        _previewCaption = RuntimeUiFactory.CreateText(viewportPanel.transform, "MediaPreviewCaption", advice, 17, TextAnchor.LowerLeft);
        RuntimeUiFactory.Stretch(_previewCaption.rectTransform, 16f, 16f, 220f, 18f);

        var stageRoot = new GameObject("MediaPreviewStage").transform;
        stageRoot.position = new Vector3(610f, 500f, 500f);
        _previewWorldRoot = stageRoot;

        CreatePreviewPedestal(stageRoot);
        CreatePreviewLighting(stageRoot);

        var mediaRoot = new GameObject("MediaModelRoot").transform;
        mediaRoot.SetParent(stageRoot, false);
        mediaRoot.localPosition = new Vector3(0f, 0.35f, 0f);
        _previewModelRoot = mediaRoot;

        var stand = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        stand.name = "DishStand";
        stand.transform.SetParent(mediaRoot, false);
        stand.transform.localPosition = new Vector3(0f, 0.35f, 0f);
        stand.transform.localScale = new Vector3(0.05f, 0.35f, 0.05f);
        ApplyPreviewMaterial(stand.GetComponent<Renderer>(), new Color(0.5f, 0.52f, 0.55f), 0.7f, 0.6f);
        Destroy(stand.GetComponent<Collider>());

        var bowl = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        bowl.name = "DishBowl";
        bowl.transform.SetParent(mediaRoot, false);
        bowl.transform.localPosition = new Vector3(0f, 0.75f, 0.05f);
        bowl.transform.localScale = new Vector3(0.85f, 0.45f, 0.85f);
        bowl.transform.localRotation = Quaternion.Euler(-30f, 0f, 0f);
        ApplyPreviewMaterial(bowl.GetComponent<Renderer>(), new Color(0.24f, 0.26f, 0.28f), 0.3f, 0.4f);
        Destroy(bowl.GetComponent<Collider>());

        var feedhorn = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        feedhorn.name = "Feedhorn";
        feedhorn.transform.SetParent(mediaRoot, false);
        feedhorn.transform.localPosition = new Vector3(0f, 1.05f, -0.15f);
        feedhorn.transform.localScale = new Vector3(0.02f, 0.22f, 0.02f);
        feedhorn.transform.localRotation = Quaternion.Euler(-30f, 0f, 0f);
        ApplyPreviewMaterial(feedhorn.GetComponent<Renderer>(), new Color(0.5f, 0.52f, 0.55f), 0.8f, 0.6f);
        Destroy(feedhorn.GetComponent<Collider>());

        var tip = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        tip.name = "ReceiverTip";
        tip.transform.SetParent(mediaRoot, false);
        tip.transform.localPosition = new Vector3(0f, 1.25f, -0.28f);
        tip.transform.localScale = Vector3.one * 0.08f;
        Color signalCol = new Color(0.96f, 0.44f, 0.84f);
        ApplyPreviewMaterial(tip.GetComponent<Renderer>(), signalCol, 0.1f, 0.9f, signalCol * 2f);
        Destroy(tip.GetComponent<Collider>());

        for (int w = 0; w < 3; w++)
        {
            var wave = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            wave.name = $"BroadcastWave_{w}";
            wave.transform.SetParent(mediaRoot, false);
            wave.transform.localPosition = new Vector3(0f, 1.55f, -0.45f);
            wave.transform.localScale = Vector3.zero;
            wave.transform.localRotation = Quaternion.Euler(60f, 0f, 0f);
            ApplyPreviewMaterial(wave.GetComponent<Renderer>(), new Color(signalCol.r, signalCol.g, signalCol.b, 0.4f), 0f, 0.9f, signalCol * 1.5f);
            Destroy(wave.GetComponent<Collider>());
        }

        var cameraRoot = new GameObject("MediaPreviewCamera").transform;
        cameraRoot.position = stageRoot.position + new Vector3(0f, 1.4f, 2.9f);
        cameraRoot.LookAt(stageRoot.position + new Vector3(0f, 0.9f, 0f));
        _previewCamera = cameraRoot.gameObject.AddComponent<Camera>();
        _previewCamera.clearFlags = CameraClearFlags.SolidColor;
        _previewCamera.backgroundColor = new Color(0.02f, 0.03f, 0.05f, 0f);
        _previewCamera.fieldOfView = 33f;
        _previewCamera.targetTexture = _previewTexture;
        _previewCamera.nearClipPlane = 0.01f;
        _previewCamera.farClipPlane = 20f;
    }

    private void OnBack()
    {
        SceneManager.UnloadSceneAsync(gameObject.scene);
        if (_bridge != null)
        {
            _bridge.SendToFlutterRaw("{\"type\":\"back_to_world\"}");
        }
    }
}
