using System.Collections.Generic;
using UnityEngine;

public class StadiumGPUCrowdAndAtmosphere : MonoBehaviour
{
    public enum CrowdState
    {
        IdleMurmur,             // Běžný šum stadionu mezi disciplínami
        SilenceBeforeGun,       // Napjaté ticho těsně před výstřelem na 100 m ("Set...")
        RhythmicClapForJumper,  // Rytmický potlesk pro rozběh skokana/oštěpaře (zrychluje se!)
        MexicanWave,            // Mexická vlna obíhající ovál tribun
        WorldRecordFrenzy       // Obrovský řev po výstřelu nebo překonání rekordu + blesky fotoaparátů
    }

    [Header("3D Model diváka a Materiál (se zapnutým 'Enable GPU Instancing'!)")]
    public Mesh spectatorMesh;
    public Material spectatorInstancedMaterial;

    [Header("Rozmístění tribun kolem oválu stadionu")]
    [Tooltip("Celkový počet 3D diváků (např. 25 000 až 50 000)")]
    public int totalSpectators = 30000;
    public float innerBowlRadiusX = 52f;
    public float innerBowlRadiusZ = 92f;
    public int tierRows = 35;
    public float rowHeightStep = 0.48f;
    public float rowDepthStep = 0.82f;

    [Header("Aktuální atmosféra na stadionu")]
    public CrowdState currentState = CrowdState.IdleMurmur;

    [Tooltip("Frekvence roztleskávání v Hz (zrychluje z 1.3 Hz na 3.2 Hz, jak se skokan blíží k prknu!)")]
    [Range(1.0f, 3.8f)] public float rhythmicClapFrequencyHz = 1.4f;

    [Header("Blesky fotoaparátů na tribunách (Particle System nastavený na krátké bílé záblesky)")]
    public ParticleSystem cameraFlashbulbsParticles;

    [Header("Audio atmosféry stadionu")]
    public AudioSource crowdAmbientSource;
    public AudioSource rhythmicClapAudioSource;
    public AudioClip clapBeatClip;

    private struct SpectatorInstanceData
    {
        public Vector3 basePosition;
        public Quaternion baseRotation;
        public float stadiumAngleRad; // Úhel na oválu (-PI až +PI) pro mexickou vlnu
        public float individualPhase; // Náhodná fáze, aby všichni neskákali jako klony
    }

    private const int BatchSize = 1023; // Maximální velikost jedné GPU Instancing dávky v Unity
    private SpectatorInstanceData[] _spectators;
    private List<Matrix4x4[]> _matrixBatches = new List<Matrix4x4[]>();
    private List<MaterialPropertyBlock> _propertyBlocks = new List<MaterialPropertyBlock>();

    private float _clapTimer = 0f;
    private float _waveAngleRad = 0f;

    public int BatchCount => _matrixBatches != null ? _matrixBatches.Count : 0;
    public int SpectatorCount => _spectators != null ? _spectators.Length : 0;

    // Barvy oblečení fanoušků (národní vlajky a dresy v hledišti)
    private static readonly Color[] FanShirtPalette = new Color[]
    {
        new Color(0.85f, 0.12f, 0.12f), // Červená
        new Color(0.10f, 0.28f, 0.78f), // Modrá
        new Color(0.95f, 0.82f, 0.08f), // Žlutá
        new Color(0.92f, 0.92f, 0.94f), // Bílá
        new Color(0.08f, 0.55f, 0.22f), // Zelená
        new Color(0.95f, 0.42f, 0.05f), // Oranžová
        new Color(0.15f, 0.15f, 0.18f)  // Černá
    };

    private void Start()
    {
        GenerateStadiumBowlCrowd();
    }

    public void GenerateStadiumBowlCrowd()
    {
        _spectators = new SpectatorInstanceData[totalSpectators];
        _matrixBatches.Clear();
        _propertyBlocks.Clear();

        if (totalSpectators <= 0) return;

        int numBatches = Mathf.CeilToInt(totalSpectators / (float)BatchSize);

        for (int b = 0; b < numBatches; b++)
        {
            int countInBatch = Mathf.Min(BatchSize, totalSpectators - b * BatchSize);
            Matrix4x4[] batchMatrices = new Matrix4x4[countInBatch];
            Vector4[] batchColors = new Vector4[countInBatch];

            for (int i = 0; i < countInBatch; i++)
            {
                int globalIdx = b * BatchSize + i;

                int row = globalIdx % tierRows;
                float angle = Random.Range(-Mathf.PI, Mathf.PI);

                float rx = innerBowlRadiusX + row * rowDepthStep;
                float rz = innerBowlRadiusZ + row * rowDepthStep;

                Vector3 pos = transform.position + new Vector3(
                    Mathf.Cos(angle) * rx,
                    row * rowHeightStep,
                    Mathf.Sin(angle) * rz
                );

                // Každý divák se dívá směrem do středu plochy stadionu
                Vector3 lookDir = (transform.position - new Vector3(pos.x, transform.position.y, pos.z)).normalized;
                if (lookDir.sqrMagnitude < 0.0001f) lookDir = Vector3.forward;
                Quaternion rot = Quaternion.LookRotation(lookDir, Vector3.up);

                _spectators[globalIdx] = new SpectatorInstanceData
                {
                    basePosition = pos,
                    baseRotation = rot,
                    stadiumAngleRad = angle,
                    individualPhase = Random.Range(0f, Mathf.PI * 2f)
                };

                batchMatrices[i] = Matrix4x4.TRS(pos, rot, Vector3.one);
                batchColors[i] = FanShirtPalette[Random.Range(0, FanShirtPalette.Length)];
            }

            MaterialPropertyBlock mpb = new MaterialPropertyBlock();
            mpb.SetVectorArray("_BaseColor", batchColors);
            mpb.SetVectorArray("_Color", batchColors);

            _matrixBatches.Add(batchMatrices);
            _propertyBlocks.Add(mpb);
        }
    }

    private void Update()
    {
        if (spectatorMesh == null || spectatorInstancedMaterial == null)
            return;

        UpdateCrowdAudioAndFlashbulbs();
        UpdateAndRenderCrowdBatches();
    }

    public void UpdateCrowdAudioAndFlashbulbs()
    {
        // 1. Rytmický potlesk pro skokana o tyči / dálkaře / výškaře / oštěpaře
        if (currentState == CrowdState.RhythmicClapForJumper)
        {
            _clapTimer += Time.deltaTime * rhythmicClapFrequencyHz;
            if (_clapTimer >= 1f)
            {
                _clapTimer -= 1f;
                if (rhythmicClapAudioSource != null && clapBeatClip != null)
                {
                    rhythmicClapAudioSource.pitch = Mathf.Lerp(0.95f, 1.15f, (rhythmicClapFrequencyHz - 1f) / 2.5f);
                    rhythmicClapAudioSource.PlayOneShot(clapBeatClip, 0.9f);
                }
            }
        }

        // 2. Hlasitost šumu stadionu (při tichu před výstřelem na 100 m klesne téměř na nulu!)
        if (crowdAmbientSource != null)
        {
            float targetVol = 0.38f;
            switch (currentState)
            {
                case CrowdState.SilenceBeforeGun:
                    targetVol = 0.04f;
                    break;
                case CrowdState.WorldRecordFrenzy:
                    targetVol = 1.00f;
                    break;
                case CrowdState.MexicanWave:
                    targetVol = 0.80f;
                    break;
                default:
                    targetVol = 0.38f;
                    break;
            }
            crowdAmbientSource.volume = Mathf.Lerp(crowdAmbientSource.volume, targetVol, Time.deltaTime * 3.5f);
        }

        // 3. Blesky fotoaparátů při startu sprintu nebo světovém rekordu
        if (cameraFlashbulbsParticles != null)
        {
            var emission = cameraFlashbulbsParticles.emission;
            emission.rateOverTime = (currentState == CrowdState.WorldRecordFrenzy) ? 180f : 8f;
        }
    }

    public void UpdateAndRenderCrowdBatches()
    {
        float time = Time.time;
        _waveAngleRad = Mathf.Repeat(_waveAngleRad + Time.deltaTime * 1.35f, Mathf.PI * 2f);

        int numBatches = _matrixBatches.Count;
        for (int b = 0; b < numBatches; b++)
        {
            Matrix4x4[] batch = _matrixBatches[b];
            int count = batch.Length;

            for (int i = 0; i < count; i++)
            {
                int globalIdx = b * BatchSize + i;
                SpectatorInstanceData spec = _spectators[globalIdx];

                float jumpOffset = 0f;
                float scaleY = 1f;

                switch (currentState)
                {
                    case CrowdState.SilenceBeforeGun:
                        // Naprosté strnutí diváků před výstřelem startovní pistole
                        jumpOffset = 0f;
                        break;

                    case CrowdState.RhythmicClapForJumper:
                        // Celý stadion se synchronně pohupuje v rytmu tleskání!
                        float clapPulse = Mathf.Abs(Mathf.Sin(_clapTimer * Mathf.PI));
                        scaleY = 1f + clapPulse * 0.08f;
                        break;

                    case CrowdState.MexicanWave:
                        // Mexická vlna podle úhlu diváka na oválu stadionu
                        float currentWaveCenter = _waveAngleRad - Mathf.PI;
                        float angleDiff = Mathf.Abs(Mathf.DeltaAngle(spec.stadiumAngleRad * Mathf.Rad2Deg, currentWaveCenter * Mathf.Rad2Deg));
                        if (angleDiff < 22f)
                        {
                            float waveFactor = Mathf.Cos((angleDiff / 22f) * Mathf.PI * 0.5f);
                            jumpOffset = waveFactor * 0.55f;
                            scaleY = 1f + waveFactor * 0.18f; // Vzpažení rukou
                        }
                        break;

                    case CrowdState.WorldRecordFrenzy:
                        // Bouřlivé skákání všech fanoušků
                        jumpOffset = Mathf.Abs(Mathf.Sin(time * 9.5f + spec.individualPhase)) * 0.42f;
                        scaleY = 1.12f;
                        break;

                    default:
                        jumpOffset = Mathf.Sin(time * 1.8f + spec.individualPhase) * 0.03f;
                        break;
                }

                Vector3 animatedPos = spec.basePosition + new Vector3(0f, jumpOffset, 0f);
                batch[i] = Matrix4x4.TRS(animatedPos, spec.baseRotation, new Vector3(1f, scaleY, 1f));
            }

            if (spectatorMesh != null && spectatorInstancedMaterial != null)
            {
                Graphics.DrawMeshInstanced(spectatorMesh, 0, spectatorInstancedMaterial, batch, count, _propertyBlocks[b]);
            }
        }
    }
}
