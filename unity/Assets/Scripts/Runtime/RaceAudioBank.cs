using UnityEngine;

[CreateAssetMenu(menuName = "Athletics/Audio/Race Audio Bank", fileName = "RaceAudioBank")]
public sealed class RaceAudioBank : ScriptableObject
{
    [Header("Race Cues")]
    public AudioClip countdownClip;
    public AudioClip startClip;
    public AudioClip finishClip;

    [Header("Loops")]
    public AudioClip crowdLoop;
    public AudioClip rainLoop;
    public AudioClip windLoop;

    [Header("Player Foley")]
    public AudioClip footstepClip;
    public AudioClip breathClip;
    public AudioClip uiClip;
}
