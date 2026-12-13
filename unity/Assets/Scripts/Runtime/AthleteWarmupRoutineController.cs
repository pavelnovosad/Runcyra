using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Cycles an athlete through a deterministic, seed-driven warm-up routine — stretches, track
    /// drills and small ambient breaks — via an <see cref="AthleteActionAnimator"/>. Each entry
    /// plays as a loop for a few seconds with a short idle gap in between, so a row of campus
    /// athletes with different seeds looks like a living training group rather than clones.
    /// </summary>
    public class AthleteWarmupRoutineController : MonoBehaviour
    {
        /// <summary>One scheduled routine step: the action and how long its loop holds.</summary>
        public struct RoutineStep
        {
            public AthleteAction action;
            public float holdSeconds;
        }

        [Header("Wiring")]
        public AthleteActionAnimator animator;

        [Header("Routine")]
        public int seed = 1;
        [Range(2f, 12f)] public float minHoldSeconds = 4f;
        [Range(2f, 16f)] public float maxHoldSeconds = 8f;
        [Range(0f, 5f)] public float idleGapSeconds = 1.6f;

        private static readonly AthleteAction[] Pool =
        {
            AthleteAction.QuadStretch,
            AthleteAction.HamstringReach,
            AthleteAction.ForwardLunge,
            AthleteAction.SideLunge,
            AthleteAction.CalfStretch,
            AthleteAction.TorsoTwistStretch,
            AthleteAction.ShoulderCrossStretch,
            AthleteAction.ArmCircles,
            AthleteAction.HighKnees,
            AthleteAction.ButtKicks,
            AthleteAction.JumpingJacks,
            AthleteAction.AirSquat,
            AthleteAction.AnkleHops,
            AthleteAction.ASkip,
        };

        private List<RoutineStep> _plan;
        private int _planIndex;
        private float _timer;
        private bool _inGap;

        /// <summary>
        /// Pure, deterministic routine plan for a seed: <paramref name="stepCount"/> actions drawn
        /// from the drill/stretch pool with no immediate repeats and hold times inside
        /// [<paramref name="minHold"/>, <paramref name="maxHold"/>].
        /// </summary>
        public static List<RoutineStep> BuildRoutinePlan(int seed, int stepCount, float minHold = 4f, float maxHold = 8f)
        {
            var rng = new System.Random(seed);
            var plan = new List<RoutineStep>(Mathf.Max(1, stepCount));
            var previous = AthleteAction.None;
            for (int i = 0; i < stepCount; i++)
            {
                AthleteAction pick;
                do
                {
                    pick = Pool[rng.Next(Pool.Length)];
                }
                while (pick == previous && Pool.Length > 1);
                previous = pick;

                float hold = Mathf.Lerp(minHold, maxHold, (float)rng.NextDouble());
                plan.Add(new RoutineStep { action = pick, holdSeconds = hold });
            }
            return plan;
        }

        private void Start()
        {
            if (animator == null)
            {
                animator = GetComponent<AthleteActionAnimator>();
            }
            _plan = BuildRoutinePlan(seed, 24, minHoldSeconds, maxHoldSeconds);
            // Desynchronise athletes sharing a spawn frame: start partway into the first hold.
            _timer = ((seed % 7) * 0.45f) % Mathf.Max(0.1f, idleGapSeconds + 0.5f);
            _inGap = true;
        }

        private void Update()
        {
            if (animator == null || _plan == null || _plan.Count == 0)
            {
                return;
            }

            _timer -= Time.deltaTime;
            if (_timer > 0f)
            {
                return;
            }

            if (_inGap)
            {
                var step = _plan[_planIndex];
                _planIndex = (_planIndex + 1) % _plan.Count;
                animator.Play(step.action, loop: true);
                _timer = step.holdSeconds;
                _inGap = false;
            }
            else
            {
                animator.Stop();
                _timer = idleGapSeconds;
                _inGap = true;
            }
        }
    }
}
