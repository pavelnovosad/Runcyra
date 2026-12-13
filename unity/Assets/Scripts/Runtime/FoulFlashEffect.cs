using UnityEngine;
using System.Collections;

public class FoulFlashEffect : MonoBehaviour
{
    private Material _originalMaterial;
    private Material _flashMaterial;
    private Renderer _renderer;
    private Coroutine _coroutine;

    private void Awake()
    {
        _renderer = GetComponent<Renderer>();
        if (_renderer != null)
        {
            _originalMaterial = _renderer.sharedMaterial;
            // Create a unique instance so we don't change shared material property
            _flashMaterial = new Material(_originalMaterial);
            _renderer.material = _flashMaterial;
        }
    }

    public void TriggerFlash()
    {
        if (_coroutine != null) StopCoroutine(_coroutine);
        _coroutine = StartCoroutine(FlashRoutine());
    }

    private IEnumerator FlashRoutine()
    {
        if (_renderer == null || _flashMaterial == null) yield break;

        float duration = 2.0f;
        float elapsed = 0f;
        _flashMaterial.EnableKeyword("_EMISSION");

        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            float pingPong = Mathf.PingPong(elapsed * 5f, 1f);
            // Blend between normal red and super bright glowing red emission
            Color emissionColor = Color.Lerp(Color.black, new Color(1.2f, 0.05f, 0.05f) * 5f, pingPong);
            _flashMaterial.SetColor("_EmissionColor", emissionColor);
            yield return null;
        }

        _flashMaterial.SetColor("_EmissionColor", Color.black);
    }

    private void OnDestroy()
    {
        if (_renderer != null && _originalMaterial != null)
        {
            _renderer.sharedMaterial = _originalMaterial;
        }
        if (_flashMaterial != null)
        {
            if (Application.isPlaying)
                Destroy(_flashMaterial);
            else
                DestroyImmediate(_flashMaterial);
        }
    }
}
