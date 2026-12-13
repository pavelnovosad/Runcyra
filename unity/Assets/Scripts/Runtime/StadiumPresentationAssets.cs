using UnityEngine;

[CreateAssetMenu(menuName = "Athletics/Presentation/Stadium Presentation Assets", fileName = "StadiumPresentationAssets")]
public sealed class StadiumPresentationAssets : ScriptableObject
{
    [Header("Athlete")]
    public GameObject athleteModelPrefab;
    public Material ghostMaterial;

    [Header("Set Dressing")]
    public GameObject crowdSetPrefab;
    public GameObject scoreboardSetPrefab;

    [Header("Audio")]
    public RaceAudioBank audioBank;
}
