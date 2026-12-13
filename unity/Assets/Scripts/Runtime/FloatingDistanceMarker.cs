using TMPro;
using UnityEngine;
using UnityEngine.UI;

namespace RunCyra.Stadium
{
    /// <summary>
    /// AAA Broadcast TV overlay that floats in 3D world space above an athlete's head.
    /// Displays live split times (+0.12s) and distance gaps (+0.45m) relative to the race leader.
    /// Projects as a high-fidelity billboard facing the active camera with screen-space size stabilization.
    /// </summary>
    public class FloatingDistanceMarker : MonoBehaviour
    {
        private Transform _targetRunner;
        private Canvas _canvas;
        private Image _background;
        private TextMeshProUGUI _textLabel;
        private float _offsetY = 2.25f;
        private bool _isActive = false;

        private void Start()
        {
            _targetRunner = transform;
            CreateWorldSpaceCanvas();
        }

        private void CreateWorldSpaceCanvas()
        {
            // Create Canvas GameObject
            var canvasGo = new GameObject("FloatingSplitCanvas");
            canvasGo.transform.SetParent(_targetRunner, false);
            canvasGo.transform.localPosition = new Vector3(0f, _offsetY, 0f);

            _canvas = canvasGo.AddComponent<Canvas>();
            _canvas.renderMode = RenderMode.WorldSpace;

            var scaler = canvasGo.AddComponent<CanvasScaler>();
            scaler.dynamicPixelsPerUnit = 10f;

            canvasGo.AddComponent<GraphicRaycaster>();

            // Resize RectTransform for world scale
            var rect = canvasGo.GetComponent<RectTransform>();
            rect.sizeDelta = new Vector2(120f, 32f);
            rect.localScale = new Vector3(0.015f, 0.015f, 0.015f);

            // Create glassmorphic background panel
            var panelGo = new GameObject("BackgroundPanel");
            panelGo.transform.SetParent(canvasGo.transform, false);
            _background = panelGo.AddComponent<Image>();
            
            // Paris 2024 / Olympics themed styling
            _background.color = new Color(0.04f, 0.06f, 0.12f, 0.85f);
            
            var panelRect = panelGo.GetComponent<RectTransform>();
            panelRect.anchorMin = Vector2.zero;
            panelRect.anchorMax = Vector2.one;
            panelRect.sizeDelta = Vector2.zero;

            // Create Text label
            var textGo = new GameObject("SplitText");
            textGo.transform.SetParent(panelGo.transform, false);
            _textLabel = textGo.AddComponent<TextMeshProUGUI>();
            _textLabel.fontSize = 14f;
            _textLabel.alignment = TextAlignmentOptions.Center;
            _textLabel.fontStyle = FontStyles.Bold;
            _textLabel.color = Color.white;

            var textRect = textGo.GetComponent<RectTransform>();
            textRect.anchorMin = Vector2.zero;
            textRect.anchorMax = Vector2.one;
            textRect.sizeDelta = Vector2.zero;

            _textLabel.text = "";
        }

        private void Update()
        {
            var controller = StadiumRaceController.Instance;
            if (controller == null || _textLabel == null || _canvas == null) return;

            // Only show splits during active running race phase
            bool raceIsRunning = controller.IsRaceActive();
            if (!raceIsRunning)
            {
                if (_isActive)
                {
                    _isActive = false;
                    _canvas.gameObject.SetActive(false);
                }
                return;
            }

            if (!_isActive)
            {
                _isActive = true;
                _canvas.gameObject.SetActive(true);
            }

            // Find all runners in the controller
            var runners = controller.GetAllRunners();
            if (runners == null || runners.Count == 0) return;

            // 1. Identify current race leader
            Transform leader = null;
            float maxZ = -9999f;
            foreach (var r in runners)
            {
                if (r != null && r.position.z > maxZ)
                {
                    maxZ = r.position.z;
                    leader = r;
                }
            }

            if (leader == null) return;

            // 2. Compute relative splits
            float currentZ = _targetRunner.position.z;
            float speed = 10f; // fallback default
            
            var procAnim = _targetRunner.GetComponent<Athlete.AthleteProceduralAnimation>();
            if (procAnim != null && procAnim.speed > 0.1f)
            {
                speed = procAnim.speed;
            }

            if (_targetRunner == leader)
            {
                // Leader gets a special prestige gold indicator
                _textLabel.text = "LEADER";
                _textLabel.color = new Color(1.00f, 0.82f, 0.15f, 1f); // Prestige Gold
                _background.color = new Color(0.02f, 0.04f, 0.08f, 0.90f);
            }
            else
            {
                // Competitors behind leader get split margins
                float deltaDist = maxZ - currentZ;
                float deltaTime = deltaDist / Mathf.Max(2f, speed);

                // Combined broadcast format: "+0.12s (+1.2m)"
                _textLabel.text = $"+{deltaTime:0.00}s ({deltaDist:0.0}m)";
                _textLabel.color = Color.white;
                _background.color = new Color(0.04f, 0.06f, 0.12f, 0.78f);
            }

            // 3. Billboard rotation towards active camera
            var cam = UnityEngine.Camera.main;
            if (cam != null)
            {
                _canvas.transform.LookAt(_canvas.transform.position + cam.transform.forward);
                
                // Screen-space scale stabilization (prevent marker from becoming microscopic at distance)
                float distToCam = Vector3.Distance(_canvas.transform.position, cam.transform.position);
                float stableScale = Mathf.Clamp(distToCam * 0.0022f, 0.010f, 0.035f);
                _canvas.transform.localScale = new Vector3(stableScale, stableScale, stableScale);
            }
        }
    }
}
