using System;
using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Input
{
    /// <summary>
    /// Mobile-first input controller for all race interactions.
    ///
    /// Gestures handled:
    ///   Tap              – single tap anywhere → rhythm stride tap / start tap
    ///   Double Tap       – sprint boost trigger
    ///   Long Press       – hold for acceleration accumulation
    ///   Swipe Left/Right – lane change (if game mode supports it)
    ///   Swipe Up         – hurdle leap timing
    ///   Swipe Down       – baton pass / relay
    ///   Pinch            – zoom camera (spectator mode)
    ///   Two-finger Swipe – slow-motion replay scrub
    ///
    /// All gesture events are fired as static events for zero-allocation listening.
    /// Handles both touch (mobile) and mouse click (editor).
    ///
    /// Input zones:
    ///   Left  30%: secondary hand action
    ///   Right 30%: primary hand action
    ///   Centre 40%: rhythm / split tap
    /// </summary>
    public class MobileInputController : MonoBehaviour
    {
        public static MobileInputController Instance { get; private set; }

        // ── Events ────────────────────────────────────────────────────────────────
        public static event Action<Vector2>   OnTap;
        public static event Action<Vector2>   OnDoubleTap;
        public static event Action<float>     OnLongPress;         // press duration
        public static event Action<Vector2>   OnSwipeLeft;
        public static event Action<Vector2>   OnSwipeRight;
        public static event Action<Vector2>   OnSwipeUp;
        public static event Action<Vector2>   OnSwipeDown;
        public static event Action<float>     OnPinch;             // delta scale
        public static event Action<InputZone> OnZoneTap;
        public static event Action            OnRhythmTap;         // for stride rhythm

        public enum InputZone { Left, Centre, Right }

        [Header("Gesture Thresholds")]
        public float doubleTapMaxInterval = 0.28f;
        public float longPressThreshold   = 0.4f;
        public float swipeMinDistance     = 60f;    // pixels
        public float swipeMaxTime         = 0.4f;

        // ── Private state ─────────────────────────────────────────────────────────
        private struct TouchData
        {
            public Vector2 startPos;
            public float   startTime;
            public bool    moved;
        }

        private readonly Dictionary<int, TouchData> _touches = new();
        private float  _lastTapTime   = -1f;
        private float  _lastTapX;
        private bool   _longPressFired;

        // ── Input zones ───────────────────────────────────────────────────────────
        private InputZone GetZone(Vector2 screenPos)
        {
            float norm = screenPos.x / Screen.width;
            return norm < 0.3f ? InputZone.Left
                 : norm > 0.7f ? InputZone.Right
                 : InputZone.Centre;
        }

        void Awake()
        {
            if (Instance != null && Instance != this) { Destroy(gameObject); return; }
            Instance = this;
        }

        void Update()
        {
#if UNITY_EDITOR || UNITY_STANDALONE
            HandleMouseInput();
#else
            HandleTouchInput();
#endif
        }

        // ── Touch input ───────────────────────────────────────────────────────────
        private void HandleTouchInput()
        {
            foreach (var touch in UnityEngine.Input.touches)
            {
                int id = touch.fingerId;
                switch (touch.phase)
                {
                    case TouchPhase.Began:
                        _touches[id] = new TouchData
                        {
                            startPos  = touch.position,
                            startTime = Time.realtimeSinceStartup,
                            moved     = false,
                        };
                        _longPressFired = false;
                        break;

                    case TouchPhase.Moved:
                        if (_touches.TryGetValue(id, out var td))
                        {
                            if (Vector2.Distance(touch.position, td.startPos) > 10f)
                            {
                                var tdu = td; tdu.moved = true; _touches[id] = tdu;
                            }
                        }
                        break;

                    case TouchPhase.Stationary:
                        if (_touches.TryGetValue(id, out var tds))
                        {
                            float held = Time.realtimeSinceStartup - tds.startTime;
                            if (!_longPressFired && held >= longPressThreshold)
                            {
                                _longPressFired = true;
                                OnLongPress?.Invoke(held);
                            }
                        }
                        break;

                    case TouchPhase.Ended:
                    case TouchPhase.Canceled:
                        if (_touches.TryGetValue(id, out var tde))
                        {
                            float dur  = Time.realtimeSinceStartup - tde.startTime;
                            Vector2 d  = touch.position - tde.startPos;
                            float dist = d.magnitude;

                            if (!tde.moved && !_longPressFired)
                            {
                                ProcessTap(touch.position, dur);
                            }
                            else if (dist > swipeMinDistance && dur < swipeMaxTime)
                            {
                                ProcessSwipe(d, touch.position);
                            }
                            _touches.Remove(id);
                        }
                        break;
                }
            }

            // Pinch detection (two fingers)
            if (UnityEngine.Input.touchCount == 2)
            {
                var t0 = UnityEngine.Input.GetTouch(0);
                var t1 = UnityEngine.Input.GetTouch(1);
                float prevDist = Vector2.Distance(t0.position - t0.deltaPosition,
                                                  t1.position - t1.deltaPosition);
                float curDist  = Vector2.Distance(t0.position, t1.position);
                float delta    = curDist - prevDist;
                if (Mathf.Abs(delta) > 2f)
                    OnPinch?.Invoke(delta / Screen.height);
            }
        }

        // ── Mouse input (editor) ──────────────────────────────────────────────────
        private float _mouseDownTime;
        private Vector2 _mouseDownPos;
        private bool _mouseMoved;
        private bool _mouseLongFired;

        private void HandleMouseInput()
        {
            if (UnityEngine.Input.GetMouseButtonDown(0))
            {
                _mouseDownTime  = Time.realtimeSinceStartup;
                _mouseDownPos   = UnityEngine.Input.mousePosition;
                _mouseMoved     = false;
                _mouseLongFired = false;
            }
            if (UnityEngine.Input.GetMouseButton(0))
            {
                if (Vector2.Distance(UnityEngine.Input.mousePosition, _mouseDownPos) > 10f)
                    _mouseMoved = true;

                float held = Time.realtimeSinceStartup - _mouseDownTime;
                if (!_mouseLongFired && held >= longPressThreshold)
                {
                    _mouseLongFired = true;
                    OnLongPress?.Invoke(held);
                }
            }
            if (UnityEngine.Input.GetMouseButtonUp(0))
            {
                float dur  = Time.realtimeSinceStartup - _mouseDownTime;
                Vector2 d  = (Vector2)UnityEngine.Input.mousePosition - _mouseDownPos;

                if (!_mouseMoved && !_mouseLongFired)
                    ProcessTap(UnityEngine.Input.mousePosition, dur);
                else if (d.magnitude > swipeMinDistance && dur < swipeMaxTime)
                    ProcessSwipe(d, UnityEngine.Input.mousePosition);
            }
        }

        // ── Gesture processing ────────────────────────────────────────────────────
        private void ProcessTap(Vector2 screenPos, float duration)
        {
            float now  = Time.realtimeSinceStartup;
            bool  dbl  = (now - _lastTapTime) < doubleTapMaxInterval;
            _lastTapTime = now;
            _lastTapX    = screenPos.x;

            if (dbl)
            {
                OnDoubleTap?.Invoke(screenPos);
            }
            else
            {
                OnTap?.Invoke(screenPos);
                OnZoneTap?.Invoke(GetZone(screenPos));
                OnRhythmTap?.Invoke();  // every tap is a rhythm tap opportunity
            }
        }

        private void ProcessSwipe(Vector2 delta, Vector2 endPos)
        {
            float ax = Mathf.Abs(delta.x), ay = Mathf.Abs(delta.y);
            if (ax > ay)
            {
                if (delta.x < 0) OnSwipeLeft?.Invoke(endPos);
                else             OnSwipeRight?.Invoke(endPos);
            }
            else
            {
                if (delta.y > 0) OnSwipeUp?.Invoke(endPos);
                else             OnSwipeDown?.Invoke(endPos);
            }
        }

        // ── Haptic feedback (mobile) ──────────────────────────────────────────────
        public static void TriggerHaptic(HapticType type)
        {
#if UNITY_IOS
            switch (type)
            {
                case HapticType.Light:  Handheld.Vibrate(); break;
                case HapticType.Medium: Handheld.Vibrate(); break;
                case HapticType.Heavy:  Handheld.Vibrate(); break;
            }
#elif UNITY_ANDROID
            Handheld.Vibrate();
#endif
        }

        public enum HapticType { Light, Medium, Heavy }
    }
}
