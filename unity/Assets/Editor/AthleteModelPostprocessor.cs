using UnityEditor;

namespace RunCyra.Editor
{
    /// <summary>
    /// Modely atleta musí být čitelné z CPU.
    ///
    /// Unity Cloth si při zapnutí přečte vrcholy sítě; bez „Read/Write Enabled"
    /// se simulace látky tiše nespustí a dres zůstane přilepený ke kůži.
    /// </summary>
    public sealed class AthleteModelPostprocessor : AssetPostprocessor
    {
        private void OnPreprocessModel()
        {
            if (assetPath.IndexOf("Resources/Models/Athlete",
                    System.StringComparison.OrdinalIgnoreCase) < 0)
            {
                return;
            }

            var importer = (ModelImporter)assetImporter;
            if (!importer.isReadable)
            {
                importer.isReadable = true;
            }
        }

        private void OnPreprocessTexture()
        {
            if (assetPath.IndexOf("Resources/Textures/Athlete",
                    System.StringComparison.OrdinalIgnoreCase) < 0)
            {
                return;
            }

            if (assetPath.EndsWith("_Normal.png", System.StringComparison.OrdinalIgnoreCase))
            {
                var importer = (TextureImporter)assetImporter;
                importer.textureType = TextureImporterType.NormalMap;
                importer.sRGBTexture = false;
            }
        }
    }
}
