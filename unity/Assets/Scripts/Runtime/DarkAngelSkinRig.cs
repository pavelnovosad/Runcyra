using System.Collections.Generic;
using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Everything the Dark Angel animator needs to drive: the two wing bone chains
    /// with their feathers, the floating halo and the emissive armour accents.
    /// Built by <see cref="DarkAngelSkinBuilder"/>, consumed by
    /// <see cref="DarkAngelWingAnimator"/> and <see cref="DarkAngelVfxDirector"/>.
    /// </summary>
    public sealed class DarkAngelSkinRig
    {
        /// <summary>One wing: the arm spars plus the draconic hand hanging off them.</summary>
        public sealed class Wing
        {
            public bool isLeft;
            /// <summary>+1 / −1 flip that mirrors sweep and twist between the sides.</summary>
            public float chordSign;
            public Transform root;      // shoulder attachment, carries whole-wing sweep
            public Transform humerus;
            public Transform radius;
            public Transform carpus;
            public Transform digit;     // finger 0 — the leading spar of the hand
            public Transform tip;       // trail/VFX anchor at the end of the digit

            /// <summary>Wing fingers fanning from the wrist, outermost first. Index 0's
            /// proximal segment is the same transform as <see cref="digit"/>.</summary>
            public Transform[] fingerProximal = new Transform[0];
            public Transform[] fingerDistal = new Transform[0];
            public Quaternion[] fingerProximalRest = new Quaternion[0];
            /// <summary>Rest fan angle of each finger, degrees — the animator closes
            /// the hand by unwinding these toward the arm.</summary>
            public float[] fingerFan = new float[0];
            public Quaternion[] fingerDistalRest = new Quaternion[0];

            /// <summary>Skinned membrane stretched across the fingers.</summary>
            public SkinnedMeshRenderer membrane;

            /// <summary>Rest rotations captured at build time (the fully spread pose).</summary>
            public Quaternion rootRest, humerusRest, radiusRest, carpusRest, digitRest;

            /// <summary>Previous-frame world rotation of each bone, for aeroelastic load.</summary>
            public Quaternion prevDigitWorld, prevRadiusWorld;

            /// <summary>Live spring state per finger: lag angle and its velocity.</summary>
            public float[] fingerLag = new float[0];
            public float[] fingerLagVelocity = new float[0];
            public float[] fingerSeed = new float[0];

            public Transform[] Bones => new[] { root, humerus, radius, carpus, digit };
        }

        /// <summary>Which skeleton the skin bound to, plus the athlete's measurements.</summary>
        public DarkAngelSkeleton skeleton;

        /// <summary>Halo scale that compensates for its parent's scale (the driver rig
        /// runs at 0.7); the animator multiplies its breathing on top of this.</summary>
        public float haloBaseScale = 1f;

        public Transform skinRoot;
        /// <summary>Every root object the builder created (armour hangs off the athlete's
        /// own bones, so a single skin-root destroy is not enough to clean up).</summary>
        public readonly List<Transform> parts = new List<Transform>();
        public Wing left;
        public Wing right;

        /// <summary>Simulated cloth mantle hanging off the wing roots.</summary>
        public DarkAngelMantle mantle;

        /// <summary>Halo pivot (spring-follows the head) and its shard/thorn children.</summary>
        public Transform halo;
        public readonly List<Transform> haloShards = new List<Transform>();
        /// <summary>Built orientation of each crown piece; the animator wobbles on top.</summary>
        public readonly List<Quaternion> haloShardRest = new List<Quaternion>();
        public Light haloLight;

        /// <summary>Emissive accents that pulse with effort: chest sigil, visor, veins.</summary>
        public readonly List<Renderer> emissiveAccents = new List<Renderer>();
        public Transform chestSigil;
        public Transform visor;

        /// <summary>Renderers hidden while the skin is worn, restored on unequip.</summary>
        public readonly List<Renderer> hiddenRenderers = new List<Renderer>();
        /// <summary>Body renderers re-materialled to obsidian, with their originals.</summary>
        public readonly List<KeyValuePair<Renderer, Material[]>> shroudedRenderers =
            new List<KeyValuePair<Renderer, Material[]>>();

        /// <summary>Stature in metres the whole skin was dimensioned from.</summary>
        public float unit = 1.86f;

        public bool IsValid => skinRoot != null && left != null && right != null &&
                               left.digit != null && right.digit != null;

        public int FingerCount => (left?.fingerProximal.Length ?? 0) + (right?.fingerProximal.Length ?? 0);

        public int MembraneVertexCount =>
            (left?.membrane != null && left.membrane.sharedMesh != null ? left.membrane.sharedMesh.vertexCount : 0) +
            (right?.membrane != null && right.membrane.sharedMesh != null ? right.membrane.sharedMesh.vertexCount : 0);
    }
}
