using System;
using UnityEngine;

namespace RunCyra.Modular
{
    /// <summary>
    /// Master Specification item 55: Validates character and clothing integrity.
    /// Strictly ensures all clothing items are distinct 3D meshes, properly skinned,
    /// and never mere material swaps on the Body mesh.
    /// </summary>
    public static class AthleteCharacterValidator
    {
        public struct ValidationResult
        {
            public bool isValid;
            public string errorMessage;
            public int vertexCount;
            public int triangleCount;
        }

        public static ValidationResult ValidateGarment(GameObject garmentGo, SkinnedMeshRenderer bodySmr)
        {
            var result = new ValidationResult { isValid = true };

            if (garmentGo == null)
            {
                result.isValid = false;
                result.errorMessage = "Garment GameObject is NULL!";
                return result;
            }

            var smr = garmentGo.GetComponentInChildren<SkinnedMeshRenderer>(true);
            if (smr == null)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Garment '{garmentGo.name}' is missing a SkinnedMeshRenderer!";
                return result;
            }

            if (smr.sharedMesh == null)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Garment '{garmentGo.name}' has no sharedMesh!";
                return result;
            }

            if (smr.sharedMesh.vertexCount == 0)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Garment '{garmentGo.name}' mesh is EMPTY (0 vertices)!";
                return result;
            }

            if (bodySmr != null && smr.sharedMesh == bodySmr.sharedMesh)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Fake modularity detected! Garment '{garmentGo.name}' shares the same mesh as Body!";
                return result;
            }

            if (smr.bones == null || smr.bones.Length == 0)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Garment '{garmentGo.name}' has no skinning bones assigned!";
                return result;
            }

            if (smr.rootBone == null)
            {
                result.isValid = false;
                result.errorMessage = $"ERROR: Garment '{garmentGo.name}' has no rootBone assigned!";
                return result;
            }

            result.vertexCount = smr.sharedMesh.vertexCount;
            result.triangleCount = smr.sharedMesh.triangles.Length / 3;
            return result;
        }
    }
}
