using System.Collections.Generic;
using UnityEngine;

public class OlympicParkWildlifeEcosystem : MonoBehaviour
{
    [Header("Reference na hráče / atleta (pro vyplašení zvířat při proběhnutí parkem)")]
    public Transform athleteTransform;
    public float scareDistanceMeters = 6.5f;

    [Header("1. Hejna ptáků na obloze a u stromů (Boids)")]
    public GameObject birdPrefab;
    public int birdCount = 45;
    public Vector3 birdFlightCenter = new Vector3(0f, 14f, 0f);
    public float birdFlightRadius = 35f;

    [Header("2. Veverky a zajíci v trávě parku (s útěkem ke stromům)")]
    public GameObject groundAnimalPrefab;
    public int groundAnimalCount = 25;
    public Transform[] parkTreeTrunks; // Kmeny stromů, kam se veverky schovají při vyplašení

    [Header("3. Labutě / Kachny na hladině řeky a Koi kapři pod hladinou")]
    public GameObject swanPrefab;
    public int swanCount = 8;
    public GameObject fishPrefab;
    public int fishCount = 30;
    public Transform riverCenterTransform;

    public class BirdAgent
    {
        public Transform tr;
        public SkinnedMeshRenderer smr;
        public Vector3 velocity;
        public float flapPhase;
    }

    public class GroundCritterAgent
    {
        public Transform tr;
        public Vector3 targetPos;
        public float pauseTimer;
        public bool isFleeing;
        public float hopPhase;
    }

    public class SwimmerAgent
    {
        public Transform tr;
        public Vector3 velocity;
        public float swimPhase;
        public float baseDepthY;
    }

    private readonly List<BirdAgent> _birds = new List<BirdAgent>();
    private readonly List<GroundCritterAgent> _critters = new List<GroundCritterAgent>();
    private readonly List<SwimmerAgent> _waterfowl = new List<SwimmerAgent>();
    private readonly List<SwimmerAgent> _fishes = new List<SwimmerAgent>();

    public List<BirdAgent> Birds => _birds;
    public List<GroundCritterAgent> Critters => _critters;
    public List<SwimmerAgent> Waterfowl => _waterfowl;
    public List<SwimmerAgent> Fishes => _fishes;

    public int ActiveBirdCount => _birds.Count;
    public int ActiveCritterCount => _critters.Count;
    public int ActiveWaterfowlCount => _waterfowl.Count;
    public int ActiveFishCount => _fishes.Count;

    private void Start()
    {
        InitializeEcosystem();
    }

    public void InitializeEcosystem()
    {
        SpawnBirdFlock();
        SpawnGroundCritters();
        SpawnRiverSwimmers();
    }

    public void SpawnBirdFlock()
    {
        if (birdPrefab == null) return;
        for (int i = 0; i < birdCount; i++)
        {
            Vector3 pos = transform.position + birdFlightCenter + Random.insideUnitSphere * 12f;
            pos.y = Mathf.Max(5f, pos.y);
            GameObject go = Instantiate(birdPrefab, pos, Quaternion.identity, transform);

            _birds.Add(new BirdAgent
            {
                tr = go.transform,
                smr = go.GetComponentInChildren<SkinnedMeshRenderer>(),
                velocity = Random.onUnitSphere * 6.5f,
                flapPhase = Random.Range(0f, Mathf.PI * 2f)
            });
        }
    }

    public void SpawnGroundCritters()
    {
        if (groundAnimalPrefab == null) return;
        for (int i = 0; i < groundAnimalCount; i++)
        {
            Vector2 rnd = Random.insideUnitCircle * 30f;
            Vector3 pos = transform.position + new Vector3(rnd.x, 0f, rnd.y);
            GameObject go = Instantiate(groundAnimalPrefab, pos, Quaternion.identity, transform);

            _critters.Add(new GroundCritterAgent
            {
                tr = go.transform,
                targetPos = pos + new Vector3(Random.Range(-6f, 6f), 0f, Random.Range(-6f, 6f)),
                pauseTimer = Random.Range(0.5f, 3.0f),
                hopPhase = Random.Range(0f, Mathf.PI * 2f)
            });
        }
    }

    public void SpawnRiverSwimmers()
    {
        Vector3 riverOrigin = riverCenterTransform != null ? riverCenterTransform.position : transform.position;

        if (swanPrefab != null)
        {
            for (int i = 0; i < swanCount; i++)
            {
                Vector3 pos = riverOrigin + new Vector3(Random.Range(-2f, 2f), 0f, Random.Range(-20f, 20f));
                GameObject go = Instantiate(swanPrefab, pos, Quaternion.identity, transform);
                _waterfowl.Add(new SwimmerAgent
                {
                    tr = go.transform,
                    velocity = new Vector3(Random.Range(-0.4f, 0.4f), 0f, Random.Range(-1.2f, 1.2f)),
                    swimPhase = Random.Range(0f, 6f),
                    baseDepthY = riverOrigin.y
                });
            }
        }

        if (fishPrefab != null)
        {
            for (int i = 0; i < fishCount; i++)
            {
                Vector3 pos = riverOrigin + new Vector3(Random.Range(-2.2f, 2.2f), -0.35f, Random.Range(-22f, 22f));
                GameObject go = Instantiate(fishPrefab, pos, Quaternion.identity, transform);
                _fishes.Add(new SwimmerAgent
                {
                    tr = go.transform,
                    velocity = new Vector3(Random.Range(-0.8f, 0.8f), 0f, Random.Range(-2.0f, 2.0f)),
                    swimPhase = Random.Range(0f, 6f),
                    baseDepthY = riverOrigin.y - 0.35f
                });
            }
        }
    }

    public void Update()
    {
        UpdateBirdBoids();
        UpdateGroundCritters();
        UpdateRiverSwimmers(_waterfowl, maxSpeed: 1.1f, swayAngle: 4f, maxRadius: 22f);
        UpdateRiverSwimmers(_fishes, maxSpeed: 2.4f, swayAngle: 16f, maxRadius: 24f);
    }

    /// <summary>
    /// Craig Reynolds Boids algoritmus pro realistické hejno ptáků kroužící nad parkem a stadionem.
    /// </summary>
    public void UpdateBirdBoids()
    {
        Vector3 flockHome = transform.position + birdFlightCenter;
        float dt = Time.deltaTime;

        for (int i = 0; i < _birds.Count; i++)
        {
            BirdAgent b = _birds[i];
            if (b.tr == null) continue;

            Vector3 separation = Vector3.zero;
            Vector3 alignment = Vector3.zero;
            Vector3 cohesion = Vector3.zero;
            int neighbors = 0;

            for (int j = 0; j < _birds.Count; j++)
            {
                if (i == j || _birds[j].tr == null) continue;
                Vector3 diff = b.tr.position - _birds[j].tr.position;
                float distSq = diff.sqrMagnitude;

                if (distSq < 36f) // Sousedi do 6 metrů
                {
                    if (distSq < 4.5f)
                        separation += diff / Mathf.Max(0.1f, distSq);

                    alignment += _birds[j].velocity;
                    cohesion += _birds[j].tr.position;
                    neighbors++;
                }
            }

            Vector3 accel = Vector3.zero;
            if (neighbors > 0)
            {
                alignment = (alignment / neighbors).normalized * 7.5f - b.velocity;
                cohesion = ((cohesion / neighbors) - b.tr.position).normalized * 7.5f - b.velocity;
                accel += separation * 3.2f + alignment * 1.2f + cohesion * 1.0f;
            }

            // Návrat k centru parku a udržování bezpečné výšky nad zemí
            Vector3 toHome = flockHome - b.tr.position;
            if (toHome.magnitude > birdFlightRadius)
                accel += toHome.normalized * 6.0f;

            // Vyplašení ptáků, pokud je atlet blízko
            if (athleteTransform != null && Vector3.Distance(b.tr.position, athleteTransform.position) < scareDistanceMeters * 1.5f)
            {
                accel += (b.tr.position - athleteTransform.position + Vector3.up * 5f).normalized * 15f;
            }

            b.velocity = Vector3.ClampMagnitude(b.velocity + accel * dt, 9.0f);
            if (b.velocity.sqrMagnitude < 16f)
                b.velocity = b.velocity.normalized * 4.5f;

            b.tr.position += b.velocity * dt;
            if (b.velocity.sqrMagnitude > 0.01f)
                b.tr.rotation = Quaternion.Slerp(b.tr.rotation, Quaternion.LookRotation(b.velocity), dt * 6f);

            // Animace mávání křídel (při stoupání mává rychleji, při klesání plachtí s roztaženými křídly!)
            if (b.smr != null && b.smr.sharedMesh != null && b.smr.sharedMesh.blendShapeCount > 0)
            {
                bool isGliding = b.velocity.y < -0.4f;
                b.flapPhase += dt * (isGliding ? 2f : 14f);
                float flapWeight = isGliding ? 50f : (Mathf.Sin(b.flapPhase) + 1f) * 50f;
                b.smr.SetBlendShapeWeight(0, flapWeight);
            }
        }
    }

    /// <summary>
    /// Pohyb veverek a zajíců v trávě: sbírají potravu, poskakují a při přiblížení atleta prchají ke kmeni stromu.
    /// </summary>
    public void UpdateGroundCritters()
    {
        float dt = Time.deltaTime;

        foreach (GroundCritterAgent c in _critters)
        {
            if (c.tr == null) continue;

            // Kontrola, zda kolem neběží atlet -> vyplašení a úprk k nejbližšímu stromu!
            if (athleteTransform != null && Vector3.Distance(c.tr.position, athleteTransform.position) < scareDistanceMeters)
            {
                c.isFleeing = true;
                c.pauseTimer = 0f;
                c.targetPos = FindNearestTreeOrSafeSpot(c.tr.position, athleteTransform.position);
            }

            if (c.pauseTimer > 0f && !c.isFleeing)
            {
                c.pauseTimer -= dt;
                continue;
            }

            Vector3 toTarget = c.targetPos - c.tr.position;
            toTarget.y = 0f;

            if (toTarget.magnitude < 0.35f)
            {
                c.isFleeing = false;
                c.pauseTimer = Random.Range(1.2f, 4.0f); // Zastaví se, rozhlíží se a panáčkuje
                Vector2 rnd = Random.insideUnitCircle * 8f;
                c.targetPos = c.tr.position + new Vector3(rnd.x, 0f, rnd.y);
                continue;
            }

            float moveSpeed = c.isFleeing ? 7.2f : 2.8f;
            Vector3 moveDir = toTarget.normalized;
            c.tr.position += moveDir * (moveSpeed * dt);

            // Typický skákavý pohyb veverky/zajíce v trávě (parabolické poskoky)
            c.hopPhase += dt * (c.isFleeing ? 18f : 10f);
            Vector3 pos = c.tr.position;
            pos.y = transform.position.y + Mathf.Abs(Mathf.Sin(c.hopPhase)) * 0.16f;
            c.tr.position = pos;

            if (moveDir.sqrMagnitude > 0.001f)
                c.tr.rotation = Quaternion.Slerp(c.tr.rotation, Quaternion.LookRotation(moveDir), dt * 10f);
        }
    }

    public Vector3 FindNearestTreeOrSafeSpot(Vector3 critterPos, Vector3 threatPos)
    {
        if (parkTreeTrunks != null && parkTreeTrunks.Length > 0)
        {
            Transform bestTree = null;
            float bestDist = float.MaxValue;
            foreach (Transform t in parkTreeTrunks)
            {
                if (t == null) continue;
                float d = Vector3.Distance(critterPos, t.position);
                if (d < bestDist) { bestDist = d; bestTree = t; }
            }
            if (bestTree != null) return bestTree.position;
        }
        return critterPos + (critterPos - threatPos).normalized * 10f;
    }

    /// <summary>
    /// Pohyb labutí na hladině a Koi kaprů pod hladinou řeky.
    /// </summary>
    public void UpdateRiverSwimmers(List<SwimmerAgent> list, float maxSpeed, float swayAngle, float maxRadius)
    {
        Vector3 riverOrigin = riverCenterTransform != null ? riverCenterTransform.position : transform.position;
        float dt = Time.deltaTime;

        foreach (SwimmerAgent s in list)
        {
            if (s.tr == null) continue;

            Vector3 toCenter = riverOrigin - s.tr.position;
            toCenter.y = 0f;

            if (toCenter.magnitude > maxRadius || Mathf.Abs(s.tr.position.x - riverOrigin.x) > 2.4f)
            {
                s.velocity = Vector3.Lerp(s.velocity, toCenter.normalized * maxSpeed, dt * 2f);
            }

            s.tr.position += s.velocity * dt;
            Vector3 p = s.tr.position;
            p.y = s.baseDepthY;
            s.tr.position = p;

            if (s.velocity.sqrMagnitude > 0.01f)
            {
                s.swimPhase += dt * 6.5f;
                float bodyWiggle = Mathf.Sin(s.swimPhase) * swayAngle;
                Quaternion baseRot = Quaternion.LookRotation(s.velocity.normalized, Vector3.up);
                s.tr.rotation = baseRot * Quaternion.Euler(0f, bodyWiggle, 0f);
            }
        }
    }
}
