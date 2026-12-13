using System.Collections;
using UnityEngine;

/// <summary>
/// Animates a High Jump / Pole Vault crossbar being knocked off after a failed clearance: the bar
/// tips to one side and tumbles to the ground, then can be reset to the rest position for the next
/// attempt (or the next raised height). Attach to the crossbar transform.
/// </summary>
public class CrossbarDislodgeController : MonoBehaviour
{
    [Tooltip("Seconds for the bar to fall to the ground.")]
    public float fallDuration = 0.9f;
    [Tooltip("How far the bar drops when knocked off (metres).")]
    public float fallHeight = 1.0f;

    private Vector3 _restPosition;
    private Quaternion _restRotation;
    private bool _dislodged;
    private bool _captured;

    public bool IsDislodged => _dislodged;

    private void Awake()
    {
        CaptureRest();
    }

    /// <summary>Records the current transform as the resting (on-the-pegs) pose.</summary>
    public void CaptureRest()
    {
        _restPosition = transform.localPosition;
        _restRotation = transform.localRotation;
        _captured = true;
    }

    /// <summary>Knocks the bar off toward <paramref name="side"/> (+1 right, −1 left).</summary>
    public void Dislodge(float side = 1f)
    {
        if (_dislodged)
        {
            return;
        }
        if (!_captured)
        {
            CaptureRest();
        }
        _dislodged = true;
        RunCyra.Bridge.FlutterBridgeController.SendHaptic("error");
        if (isActiveAndEnabled)
        {
            StartCoroutine(Fall(Mathf.Sign(side == 0f ? 1f : side)));
        }
    }

    /// <summary>Restores the bar to its resting pose (e.g. when raising the bar for a new height).</summary>
    public void ResetBar(bool isHighJump = true)
    {
        StopAllCoroutines();
        if (_captured)
        {
            transform.localPosition = _restPosition;
            transform.localRotation = _restRotation;
        }
        _dislodged = false;

        // World Athletics Rule TR26: Crossbar sag compliance verification
        RunCyra.Stadium.CrossbarElasticDeflectionEngine.Instance?.TestCrossbarCompliance(
            isHighJump,
            isHighJump ? 18.5f : 24.0f);
    }

    private IEnumerator Fall(float side)
    {
        Vector3 from = transform.localPosition;
        Vector3 to = from + new Vector3(side * 0.25f, -fallHeight, 0f);
        Quaternion fromRot = transform.localRotation;
        Quaternion toRot = fromRot * Quaternion.Euler(0f, 0f, side * -85f);

        float t = 0f;
        while (t < fallDuration)
        {
            float k = t / fallDuration;
            // Ease-in (gravity-like acceleration) on the drop, smooth tip on the rotation.
            transform.localPosition = Vector3.Lerp(from, to, k * k);
            transform.localRotation = Quaternion.Slerp(fromRot, toRot, Mathf.SmoothStep(0f, 1f, k));
            t += Time.deltaTime;
            yield return null;
        }
        transform.localPosition = to;
        transform.localRotation = toRot;
    }
}
