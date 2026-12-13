using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using TMPro;

public class StadiumAnnouncerSystem : MonoBehaviour
{
    private Image _borderPanel;
    private Image _bgPanel;
    private TextMeshProUGUI _announcementText;
    private CanvasGroup _canvasGroup;
    private AudioSource _audioSource;
    private AudioClip _chimeClip;

    private int _lastFalseStarts = 0;
    private bool _wasRunning = false;
    private bool _wasSequenceActive = false;
    private bool _wasFinished = false;
    private int _lastPlace = -1;
    private bool _wasClearingHurdle = false;
    private int _hurdleAnnouncementsCount = 0;
    private int _leadShiftsCount = 0;

    private Coroutine _displayCoroutine;

    private void Start()
    {
        // Construct UI hierarchy procedurally
        var borderGo = new GameObject("AnnouncerBorder");
        borderGo.transform.SetParent(transform, false);
        var borderRect = borderGo.AddComponent<RectTransform>();
        borderRect.anchorMin = new Vector2(0.5f, 1f);
        borderRect.anchorMax = new Vector2(0.5f, 1f);
        borderRect.pivot = new Vector2(0.5f, 1f);
        borderRect.anchoredPosition = new Vector3(0f, -30f, 0f);
        borderRect.sizeDelta = new Vector2(704f, 64f);
        _borderPanel = borderGo.AddComponent<Image>();
        _borderPanel.color = new Color(1f, 1f, 1f, 0.15f);

        var bgGo = new GameObject("AnnouncerBg");
        bgGo.transform.SetParent(borderGo.transform, false);
        var bgRect = bgGo.AddComponent<RectTransform>();
        bgRect.anchorMin = Vector2.zero;
        bgRect.anchorMax = Vector2.one;
        bgRect.offsetMin = new Vector2(2f, 2f);
        bgRect.offsetMax = new Vector2(-2f, -2f);
        _bgPanel = bgGo.AddComponent<Image>();
        _bgPanel.color = new Color(0.04f, 0.08f, 0.12f, 0.85f);

        var textGo = new GameObject("AnnouncerText");
        textGo.transform.SetParent(bgGo.transform, false);
        var textRect = textGo.AddComponent<RectTransform>();
        textRect.anchorMin = Vector2.zero;
        textRect.anchorMax = Vector2.one;
        textRect.offsetMin = new Vector2(10f, 5f);
        textRect.offsetMax = new Vector2(-10f, -5f);
        _announcementText = textGo.AddComponent<TextMeshProUGUI>();
        _announcementText.fontSize = 24;
        _announcementText.color = Color.white;
        _announcementText.alignment = TextAlignmentOptions.Center;
        if (TMP_Settings.defaultFontAsset != null)
        {
            _announcementText.font = TMP_Settings.defaultFontAsset;
        }

        _canvasGroup = borderGo.AddComponent<CanvasGroup>();
        _canvasGroup.alpha = 0f; // Start invisible

        _audioSource = gameObject.AddComponent<AudioSource>();
        _chimeClip = CreateDoubleBeepChime();
    }

    private void Update()
    {
        var controller = StadiumRaceController.Instance;
        if (controller == null) return;

        // 1. Detect false starts
        if (controller.FalseStartsCount > _lastFalseStarts)
        {
            _lastFalseStarts = controller.FalseStartsCount;
            Announce("Ulitý start! Závodníci se vrací do bloků.");
            return;
        }

        // 2. Detect countdown start
        if (controller.IsRaceSequenceActive && !controller.IsRunning && !controller.IsRaceFinished)
        {
            if (!_wasSequenceActive)
            {
                _wasSequenceActive = true;
                _wasRunning = false;
                _wasFinished = false;
                _lastPlace = -1;
                _hurdleAnnouncementsCount = 0;
                _leadShiftsCount = 0;
                Announce("Závodníci na startovní čáry... Připravit.");
            }
        }
        else
        {
            _wasSequenceActive = controller.IsRaceSequenceActive;
        }

        // 3. Detect start gun
        if (controller.IsRunning && !_wasRunning && !controller.IsRaceFinished)
        {
            _wasRunning = true;
            Announce("Zelené světlo, odstartováno!");
        }

        // 4. Detect hurdle clearance
        if (controller.IsRunning && controller.IsHurdleEvent && !controller.IsRaceFinished)
        {
            bool isClearing = controller.IsClearingHurdle;
            if (isClearing && !_wasClearingHurdle && _hurdleAnnouncementsCount < 2)
            {
                _hurdleAnnouncementsCount++;
                Announce("Vynikající překážka na dráze 4!");
            }
            _wasClearingHurdle = isClearing;
        }

        // 5. Detect lead shifts
        if (controller.IsRunning && !controller.IsRaceFinished)
        {
            int currentPlace = controller.GetCurrentPlace();
            if (_lastPlace != -1 && currentPlace != _lastPlace && _leadShiftsCount < 2)
            {
                _leadShiftsCount++;
                if (currentPlace == 1)
                {
                    Announce("Boj o první místo vrcholí!");
                }
                else if (_lastPlace == 1 && currentPlace > 1)
                {
                    Announce("Soupeři útočí!");
                }
            }
            _lastPlace = currentPlace;
        }

        // 6. Detect finish line
        if (controller.IsRaceFinished && !_wasFinished)
        {
            _wasFinished = true;
            Announce("Cíl! Neuvěřitelný finiš!");
        }
    }

    public void Announce(string text)
    {
        if (_displayCoroutine != null)
        {
            StopCoroutine(_displayCoroutine);
        }
        _displayCoroutine = StartCoroutine(DisplayAnnounceRoutine(text));
    }

    private IEnumerator DisplayAnnounceRoutine(string text)
    {
        // Play procedural chime
        if (_audioSource != null && _chimeClip != null)
        {
            _audioSource.PlayOneShot(_chimeClip);
        }

        _announcementText.text = "";

        // Fade in
        float elapsed = 0f;
        float duration = 0.25f;
        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            _canvasGroup.alpha = Mathf.Lerp(0f, 1f, elapsed / duration);
            yield return null;
        }
        _canvasGroup.alpha = 1f;

        // Typewriter
        string currentText = "";
        for (int i = 0; i < text.Length; i++)
        {
            currentText += text[i];
            _announcementText.text = currentText;
            yield return new WaitForSeconds(0.025f);
        }

        // Wait
        yield return new WaitForSeconds(2.0f);

        // Fade out
        elapsed = 0f;
        while (elapsed < duration)
        {
            elapsed += Time.deltaTime;
            _canvasGroup.alpha = Mathf.Lerp(1f, 0f, elapsed / duration);
            yield return null;
        }
        _canvasGroup.alpha = 0f;
    }

    private AudioClip CreateDoubleBeepChime()
    {
        int sampleRate = 22050;
        float duration = 0.45f; // total duration
        int sampleCount = Mathf.RoundToInt(sampleRate * duration);
        float[] data = new float[sampleCount];

        for (int i = 0; i < sampleCount; i++)
        {
            float t = i / (float)sampleRate;
            float sample = 0f;
            
            // Beep 1: 0.0s to 0.12s
            if (t >= 0.0f && t < 0.12f)
            {
                float envelope = Mathf.Sin((t / 0.12f) * Mathf.PI);
                sample = Mathf.Sin(t * 880f * Mathf.PI * 2f) * envelope * 0.25f;
            }
            // Beep 2: 0.16s to 0.35s
            else if (t >= 0.16f && t < 0.35f)
            {
                float envelope = Mathf.Sin(((t - 0.16f) / 0.19f) * Mathf.PI);
                sample = Mathf.Sin(t * 1100f * Mathf.PI * 2f) * envelope * 0.25f;
            }
            data[i] = sample;
        }

        AudioClip clip = AudioClip.Create("StadiumChime", sampleCount, 1, sampleRate, false);
        clip.SetData(data, 0);
        return clip;
    }
}
