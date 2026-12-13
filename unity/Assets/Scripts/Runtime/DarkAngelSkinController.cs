using UnityEngine;

namespace RunCyra.Athlete
{
    /// <summary>
    /// Entry point for the Dark Angel mythic skin. Attach it to an athlete root and
    /// call <see cref="Apply"/>; it builds the armour/wings/halo over whatever rig the
    /// athlete already has, wires the animator and the VFX director, and can strip
    /// itself back off when the player equips something else.
    ///
    /// The component also marks the athlete as "wearing procedural cosmetics", which
    /// the world enhancer checks before it disables non-skinned renderers on photoreal
    /// bodies — otherwise the whole skin would be culled the moment it was built.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class DarkAngelSkinController : MonoBehaviour
    {
        /// <summary>Prefix every object of this skin carries, so other systems can spot it.</summary>
        public const string PartPrefix = "DA_";

        private DarkAngelSkinRig _rig;
        private DarkAngelWingAnimator _animator;
        private DarkAngelVfxDirector _vfx;

        public DarkAngelSkinRig Rig => _rig;
        public DarkAngelWingAnimator Animator => _animator;
        public bool IsBuilt => _rig != null && _rig.IsValid;

        /// <summary>True when the athlete's saved loadout has the skin equipped.</summary>
        public static bool IsEquipped(WorldGameState state)
        {
            if (state?.inventory == null)
            {
                return false;
            }
            string key = "item_equipped_" + DarkAngelSkinProfile.ItemId;
            foreach (var entry in state.inventory)
            {
                if (entry != null && entry.quantity > 0 && entry.itemId == key)
                {
                    return true;
                }
            }
            return false;
        }

        /// <summary>
        /// Builds (or rebuilds) the skin on <paramref name="athleteRoot"/>.
        /// Returns null when the athlete has no procedural rig to hang it on.
        /// </summary>
        public static DarkAngelSkinController Apply(Transform athleteRoot, int qualityPreset = 2)
        {
            if (athleteRoot == null)
            {
                return null;
            }

            var anim = athleteRoot.GetComponentInChildren<AthleteProceduralAnimation>(true);
            if (anim == null)
            {
                return null;
            }

            var controller = athleteRoot.GetComponent<DarkAngelSkinController>();
            if (controller == null)
            {
                controller = athleteRoot.gameObject.AddComponent<DarkAngelSkinController>();
            }
            controller.Rebuild(anim, qualityPreset);
            return controller.IsBuilt ? controller : null;
        }

        /// <summary>Strips the skin from an athlete, restoring the original materials.</summary>
        public static void Remove(Transform athleteRoot)
        {
            if (athleteRoot == null)
            {
                return;
            }
            var controller = athleteRoot.GetComponent<DarkAngelSkinController>();
            if (controller != null)
            {
                controller.Teardown();
                Destroy(controller);
            }
        }

        private void Rebuild(AthleteProceduralAnimation anim, int qualityPreset)
        {
            Teardown();

            _rig = DarkAngelSkinBuilder.Build(anim, qualityPreset);
            if (_rig == null || !_rig.IsValid)
            {
                _rig = null;
                return;
            }

            _animator = anim.gameObject.GetComponent<DarkAngelWingAnimator>();
            if (_animator == null)
            {
                _animator = anim.gameObject.AddComponent<DarkAngelWingAnimator>();
            }
            _animator.Bind(anim, _rig);

            _vfx = anim.gameObject.GetComponent<DarkAngelVfxDirector>();
            if (_vfx == null)
            {
                _vfx = anim.gameObject.AddComponent<DarkAngelVfxDirector>();
            }
            _vfx.Bind(anim, _rig, _animator, qualityPreset);
        }

        private void Teardown()
        {
            if (_vfx != null)
            {
                DestroyComponent(_vfx);
                _vfx = null;
            }
            if (_animator != null)
            {
                DestroyComponent(_animator);
                _animator = null;
            }
            if (_rig != null)
            {
                DarkAngelSkinBuilder.Unbuild(_rig);
                _rig = null;
            }
        }

        private void OnDestroy()
        {
            Teardown();
        }

        private static void DestroyComponent(Component c)
        {
            if (c == null)
            {
                return;
            }
            if (Application.isPlaying) Destroy(c); else DestroyImmediate(c);
        }
    }
}
