# Custom athlete character — drop-in guide

The athlete is driven by a **procedural skeletal driver** (`AthleteProceduralAnimation`)
and rendered by a **skinned mesh** retargeted from that driver every frame
(`SkinnedBodyRetargeter`). You can replace the built-in body with a real,
photorealistic rigged character **without touching code**.

## How to add a photoreal character (the path to "looks real")

1. Get a rigged humanoid FBX with PBR textures. Free options:
   - **Mixamo** (mixamo.com) — upload/auto-rig a character, download FBX. Its bones
     are named `mixamorig:Hips`, `mixamorig:LeftArm`, … — **already supported**.
   - Any Unity **Humanoid** / asset-store character, or a Blender export using
     UE/`*_l`-`*_r` or `Bip01_*` naming — **also supported** (see alias list below).
2. Put the FBX here as **`CustomAthleteBody.fbx`** (this folder, `Resources/Models/`).
   It is loaded in preference to the built-in `AthleteBody.fbx`; delete it to revert.
3. Import settings (select the FBX in Unity):
   - **Model**: Scale Factor so the character is ~**1.8 m** tall, ground at the feet.
   - **Rig**: `Generic` (or `Humanoid`) — the transform/bone hierarchy must be kept.
   - **Materials**: `Use Embedded` / extract textures so the SkinnedMeshRenderer
     ships with a real albedo/normal/roughness material.
4. Press play. The driver retargets the new rig; its PBR material is **preserved**
   (the engine only swaps in the procedural skin shader when a mesh arrives
   untextured). Footwear/wristband accessories reparent onto the new feet/forearms.

## Bone-name aliases the retargeter accepts

Each logical bone binds to the first matching name found on the imported rig:

| Logical | Native | Mixamo | UE/Blender | 3ds Max |
|---|---|---|---|---|
| Hips | `Hips` | `mixamorig:Hips` | `pelvis` | `Bip01_Pelvis` |
| Spine | `Spine` | `mixamorig:Spine` | `spine_01` | `Bip01_Spine` |
| Chest | `Chest` | `mixamorig:Spine2/Spine1` | `spine_03` | `Bip01_Spine2` |
| Neck | `Neck` | `mixamorig:Neck` | `neck_01` | `Bip01_Neck` |
| Head | `Head` | `mixamorig:Head` | `head` | `Bip01_Head` |
| L/R Shoulder | `L/RShoulder` | `mixamorig:Left/RightShoulder` | `clavicle_l/r` | `Bip01_L/R_Clavicle` |
| L/R UpperArm | `L/RUpperArm` | `mixamorig:Left/RightArm` | `upperarm_l/r` | `Bip01_L/R_UpperArm` |
| L/R Forearm | `L/RForearm` | `mixamorig:Left/RightForeArm` | `lowerarm_l/r` | `Bip01_L/R_Forearm` |
| L/R Hand | `L/RHand` | `mixamorig:Left/RightHand` | `hand_l/r` | `Bip01_L/R_Hand` |
| L/R Thigh | `L/RThigh` | `mixamorig:Left/RightUpLeg` | `thigh_l/r` | `Bip01_L/R_Thigh` |
| L/R Shin | `L/RShin` | `mixamorig:Left/RightLeg` | `calf_l/r` | `Bip01_L/R_Calf` |
| L/R Foot | `L/RFoot` | `mixamorig:Left/RightFoot` | `foot_l/r` | `Bip01_L/R_Foot` |

19 bones bind; the retargeter logs `bound 19 bone pairs` when fully matched
(warns if fewer than 10). Add more aliases in `SkinnedBodyRetargeter.Bind`.

## Why this is the realism path

The built-in `AthleteBody.fbx` is procedurally generated (smooth but anatomy-light,
no baked PBR maps). True photorealism needs an artist/scan-quality mesh with
albedo + normal + roughness + AO maps — exactly what a Mixamo/asset-store character
provides. This pipeline lets you drop one in; everything else (gait, kit colour,
bib, accessories, finish reactions) keeps working through the driver.

The shipped default is **Microsoft Rocketbox `Sports_Male_01`** (MIT licence) — a
lean athlete in shorts. To use a different one, download any avatar from
github.com/microsoft/Microsoft-Rocketbox (its `Export/*.fbx` → `CustomAthleteBody.fbx`
here, its `Textures/*.tga` → `Assets/Art/RocketboxTex/`) and run
**Tools ▸ RunCyra ▸ Setup Rocketbox Athlete** (the tool auto-detects the texture
prefix and rebuilds the skin materials).

## Custom STADIUM mesh (same idea)

Drop a real stadium model at **`Resources/Models/CustomStadium.fbx`**. On load it is
instantiated, auto-fitted (~150 m footprint, dropped to ground, centred on the track
bowl) and **replaces the procedural cube stands** — the track surface, lane markings
and the GPU-instanced crowd stay aligned. Remove the file to revert to the procedural
stadium. See `WorldRuntimeEnhancer.TryLoadCustomStadium`.
