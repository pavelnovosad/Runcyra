using UnityEngine;
using UnityEngine.EventSystems;

public class WorldMapCameraController : MonoBehaviour
{
    [Header("Orbit")]
    public Transform target;
    public float distance = 38f;
    public float minDistance = 22f;
    public float maxDistance = 58f;
    public float yaw = 28f;
    public float pitch = 58f;

    [Header("Pan / Zoom / Rotate")]
    public float panSpeed = 0.02f;
    public float rotateSpeed = 0.22f;
    public float zoomSpeed = 0.08f;
    public Vector2 worldBoundsX = new Vector2(-24f, 24f);
    public Vector2 worldBoundsZ = new Vector2(-24f, 24f);
    public float cameraSmoothTime = 0.16f;
    public bool enableIdleOrbit = false;
    public float idleOrbitSpeed = 4f;
    public float idleDelaySeconds = 3.5f;

    private Vector2 _lastPanPosition;
    private Vector2 _lastPinchVector;
    private Vector3 _cameraVelocity;
    private bool _panning;
    private bool _cameraDirty = true;
    private float _lastInteractionTime;
    private Vector3 _lastTargetPosition;

    private void LateUpdate()
    {
        var inputChanged = HandleInput();
        if (target != null && target.position != _lastTargetPosition)
        {
            _cameraDirty = true;
        }

        if (enableIdleOrbit && !_panning && Input.touchCount == 0 && Time.unscaledTime - _lastInteractionTime > idleDelaySeconds)
        {
            yaw += idleOrbitSpeed * Time.deltaTime;
            _cameraDirty = true;
        }

        if (inputChanged || _cameraDirty)
        {
            UpdateCameraTransform();
        }
    }

    private bool HandleInput()
    {
        if (IsPointerOverUi())
        {
            _panning = false;
            _lastPinchVector = Vector2.zero;
            return false;
        }

        var inputChanged = false;

        if (Input.touchCount == 1)
        {
            var touch = Input.GetTouch(0);
            if (touch.phase == TouchPhase.Began)
            {
                _lastPanPosition = touch.position;
                _panning = true;
                RegisterInteraction();
            }
            else if (touch.phase == TouchPhase.Moved && _panning)
            {
                var delta = touch.position - _lastPanPosition;
                _lastPanPosition = touch.position;
                Pan(delta);
                inputChanged = true;
            }
            else if (touch.phase == TouchPhase.Ended || touch.phase == TouchPhase.Canceled)
            {
                _panning = false;
            }
        }
        else
        {
            _panning = false;
        }

        if (Input.touchCount == 2)
        {
            var a = Input.GetTouch(0);
            var b = Input.GetTouch(1);
            var currentVector = b.position - a.position;
            if (_lastPinchVector == Vector2.zero)
            {
                _lastPinchVector = currentVector;
            }

            var prevDistance = _lastPinchVector.magnitude;
            var currentDistance = currentVector.magnitude;
            var delta = currentDistance - prevDistance;
            Zoom(-delta * zoomSpeed);

            var currentAngle = Vector2.SignedAngle(_lastPinchVector, currentVector);
            Rotate(currentAngle * 0.02f);
            _lastPinchVector = currentVector;
            RegisterInteraction();
            inputChanged = true;
        }
        else
        {
            _lastPinchVector = Vector2.zero;
        }

        if (Input.GetMouseButtonDown(0))
        {
            _lastPanPosition = Input.mousePosition;
            _panning = true;
            RegisterInteraction();
        }
        else if (Input.GetMouseButton(0) && _panning)
        {
            var delta = (Vector2)Input.mousePosition - _lastPanPosition;
            _lastPanPosition = Input.mousePosition;
            Pan(delta);
            inputChanged = true;
        }
        else if (Input.GetMouseButtonUp(0))
        {
            _panning = false;
        }

        var scroll = Input.mouseScrollDelta.y;
        if (Mathf.Abs(scroll) > 0.01f)
        {
            Zoom(-scroll * 1.8f);
            inputChanged = true;
        }

        return inputChanged;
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

    private void Pan(Vector2 delta)
    {
        var right = Quaternion.Euler(0f, yaw, 0f) * Vector3.right;
        var forward = Quaternion.Euler(0f, yaw, 0f) * Vector3.forward;
        var pan = (-right * delta.x - forward * delta.y) * panSpeed;
        if (target != null)
        {
            var position = target.position + pan;
            position.x = Mathf.Clamp(position.x, worldBoundsX.x, worldBoundsX.y);
            position.z = Mathf.Clamp(position.z, worldBoundsZ.x, worldBoundsZ.y);
            target.position = position;
            _cameraDirty = true;
        }
        RegisterInteraction();
    }

    private void Rotate(float deltaYaw)
    {
        yaw += deltaYaw * rotateSpeed;
        _cameraDirty = true;
        RegisterInteraction();
    }

    private void Zoom(float delta)
    {
        distance = Mathf.Clamp(distance + delta, minDistance, maxDistance);
        _cameraDirty = true;
        RegisterInteraction();
    }

    private void RegisterInteraction()
    {
        _lastInteractionTime = Time.unscaledTime;
        MobilePerformanceGovernor.NotifyUserInteraction();
    }

    private void UpdateCameraTransform()
    {
        if (target == null)
        {
            return;
        }

        pitch = Mathf.Clamp(pitch, 35f, 75f);

        var rotation = Quaternion.Euler(pitch, yaw, 0f);
        var offset = rotation * new Vector3(0f, 0f, -distance);
        var targetPosition = target.position + offset;
        var previousPosition = transform.position;
        var previousRotation = transform.rotation;
        transform.position = Vector3.SmoothDamp(
            transform.position,
            targetPosition,
            ref _cameraVelocity,
            cameraSmoothTime
        );
        transform.rotation = Quaternion.Slerp(
            transform.rotation,
            rotation,
            1f - Mathf.Exp(-10f * Time.deltaTime)
        );
        _lastTargetPosition = target.position;
        _cameraDirty =
            Vector3.SqrMagnitude(transform.position - targetPosition) > 0.0001f ||
            Quaternion.Angle(transform.rotation, rotation) > 0.05f ||
            Vector3.SqrMagnitude(transform.position - previousPosition) > 0.000001f ||
            Quaternion.Angle(transform.rotation, previousRotation) > 0.01f;
    }
}
