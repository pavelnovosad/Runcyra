using UnityEngine;

public class AthleteFacialAndGazeController : MonoBehaviour
{
    [Header("Reference na SkinnedMeshRenderer těla/hlavy a Animator")]
    public SkinnedMeshRenderer bodyAndHeadRenderer;
    public Animator animator;
    public TrackAndFieldAthleteFX athleteFX;

    [Header("Cíl pohledu očí a hlavy (např. Laťka, Odrazové prkno, Výsledková tabule)")]
    public Transform lookAtTarget;
    [Range(0f, 1f)] public float lookAtWeight = 0.75f;
    [Range(0f, 1f)] public float headLookWeight = 0.55f;
    [Range(0f, 1f)] public float eyesLookWeight = 1.00f;

    [Header("Intenzita výrazů (0 až 100)")]
    [Range(0f, 100f)] public float focusSquintWeight = 0f;
    [Range(0f, 100f)] public float roarEffortWeight = 0f;
    [Range(0f, 100f)] public float pantingWeight = 0f;

    private int _roarIdx = -1;
    private int _focusIdx = -1;
    private int _pantIdx = -1;

    public int RoarIndex => _roarIdx;
    public int FocusIndex => _focusIdx;
    public int PantIndex => _pantIdx;

    private void Awake()
    {
        InitializeBlendShapeIndices();
    }

    public void InitializeBlendShapeIndices()
    {
        if (bodyAndHeadRenderer != null && bodyAndHeadRenderer.sharedMesh != null)
        {
            Mesh m = bodyAndHeadRenderer.sharedMesh;
            _roarIdx  = m.GetBlendShapeIndex("Face_RoarEffort");
            _focusIdx = m.GetBlendShapeIndex("Face_FocusSquint");
            _pantIdx  = m.GetBlendShapeIndex("Face_ExhaustedPanting");
        }
    }

    public void Update()
    {
        if (bodyAndHeadRenderer == null) return;
        if (_roarIdx == -1 && _focusIdx == -1 && _pantIdx == -1)
            InitializeBlendShapeIndices();

        // Automatické propojení s úsilím (effortLevel) a únavou (fatigueLevel)
        if (athleteFX != null)
        {
            // Při odhodu oštěpu/koule nebo odrazu (effort > 0.7) atlet zařve a napne krční šlachy
            float targetRoar = Mathf.InverseLerp(0.55f, 0.95f, athleteFX.effortLevel) * 100f;
            roarEffortWeight = Mathf.Lerp(roarEffortWeight, targetRoar, Time.deltaTime * 10f);

            // Při vysoké únavě po doběhu (fatigue > 0.4) atlet dýchá otevřenými ústy
            float targetPant = Mathf.Clamp01(athleteFX.fatigueLevel - (roarEffortWeight * 0.01f)) * 100f;
            pantingWeight = Mathf.Lerp(pantingWeight, targetPant, Time.deltaTime * 5f);
        }

        if (_roarIdx != -1)  bodyAndHeadRenderer.SetBlendShapeWeight(_roarIdx, roarEffortWeight);
        if (_focusIdx != -1) bodyAndHeadRenderer.SetBlendShapeWeight(_focusIdx, focusSquintWeight);
        if (_pantIdx != -1)  bodyAndHeadRenderer.SetBlendShapeWeight(_pantIdx, pantingWeight);
    }

    /// <summary>
    /// Unity IK callback: Natáčí oči a hlavu atleta směrem k laťce, prknu nebo výsledkové tabuli.
    /// </summary>
    private void OnAnimatorIK(int layerIndex)
    {
        if (animator == null) return;

        if (lookAtTarget != null && lookAtWeight > 0.01f)
        {
            animator.SetLookAtWeight(lookAtWeight, 0.15f, headLookWeight, eyesLookWeight, 0.5f);
            animator.SetLookAtPosition(lookAtTarget.position);
        }
        else
        {
            animator.SetLookAtWeight(0f);
        }
    }
}
