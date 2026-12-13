using UnityEngine;

public class MonorailSignal : MonoBehaviour
{
    private Renderer _redLens;
    private Renderer _yellowLens;
    private Renderer _greenLens;
    private Material _redLit;
    private Material _yellowLit;
    private Material _greenLit;
    private Material _darkLens;

    private float _timer;
    private int _state = 0; // 0=Green, 1=Yellow, 2=Red

    public void Initialize(Renderer r, Renderer y, Renderer g, Material rl, Material yl, Material gl, Material dl)
    {
        _redLens = r;
        _yellowLens = y;
        _greenLens = g;
        _redLit = rl;
        _yellowLit = yl;
        _greenLit = gl;
        _darkLens = dl;
        UpdateLights();
    }

    private void Update()
    {
        _timer += Time.deltaTime;
        float stateDuration = (_state == 1) ? 2.2f : 7.0f;
        if (_timer >= stateDuration)
        {
            _timer = 0f;
            _state = (_state + 1) % 3;
            UpdateLights();
        }
    }

    private void UpdateLights()
    {
        if (_redLens != null) _redLens.sharedMaterial = (_state == 2) ? _redLit : _darkLens;
        if (_yellowLens != null) _yellowLens.sharedMaterial = (_state == 1) ? _yellowLit : _darkLens;
        if (_greenLens != null) _greenLens.sharedMaterial = (_state == 0) ? _greenLit : _darkLens;
    }
}
