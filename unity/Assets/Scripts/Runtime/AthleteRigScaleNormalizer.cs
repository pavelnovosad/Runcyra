using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// AAA Anthropometric Stature Normalizer & Ground Contact Calibrator.
    /// Normalizes imported athlete mesh and armature scale to the standard 1.85m World Athletics stature
    /// and anchors shoe soles precisely onto the track ground line (-0.46m).
    /// </summary>
    public static class AthleteRigScaleNormalizer
    {
        public const float StandardSprinterHeightMeters = 1.85f;
        public const float RawAuthoredMeshHeightMeters = 2.02885628f;
        public const float RawMeshSoleDropMeters = 0.0844297f;

        /// <summary>
        /// Calculates the exact scaling factor required to normalize raw mesh stature to standard human stature.
        /// </summary>
        public static float StatureScaleFactor => StandardSprinterHeightMeters / RawAuthoredMeshHeightMeters;

        /// <summary>
        /// Calibrates an instantiated skinned athlete body under the rig root.
        /// </summary>
        public static void NormalizeSkinnedBody(Transform skinnedInstance, float rigScale, float hipHeight, float soleY)
        {
            if (skinnedInstance == null) return;

            float scaleFactor = StatureScaleFactor;
            float soleCorrection = RawMeshSoleDropMeters * scaleFactor;

            skinnedInstance.localScale = (Vector3.one / rigScale) * scaleFactor;
            skinnedInstance.localPosition = new Vector3(0f, -(hipHeight - soleY) + (soleCorrection / rigScale), 0f);
            skinnedInstance.localRotation = Quaternion.identity;
        }

        /// <summary>
        /// Measures the total world bounds height of an athlete GameObject.
        /// </summary>
        public static float MeasureAthleteHeight(GameObject athleteRoot)
        {
            if (athleteRoot == null) return 0f;
            var renderers = athleteRoot.GetComponentsInChildren<Renderer>(true);
            if (renderers.Length == 0) return 0f;

            var bounds = renderers[0].bounds;
            for (int i = 1; i < renderers.Length; i++)
            {
                bounds.Encapsulate(renderers[i].bounds);
            }
            return bounds.size.y;
        }
    }
}
