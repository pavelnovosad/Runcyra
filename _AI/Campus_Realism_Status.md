# Campus realism status — 2026-09-09

The saved Blender copy `blender_campus/campus_game_world_realistic.blend`
contains the completed water pass plus `realism_surface.py` finishes. The
original campus is preserved. First real full-scene review image:
`work/realism/blender_after/GW_Cam_Promenade.png`; other views are still running.
This is not a claim of completed photorealism.

Surface changes: brushed facade, roof coating, foliage grading, 65 rock batches,
range relief and slope-limited snow. Isolated actual range comparisons are in
`work/realism/range_review*`. Repeated application was checked.

Critical water regression fixed: `sea` substring matched seats, seal and
seahorse. The generic sweep now requires a sea name boundary. The finish pass
restores 15 affected non-water material graphs from the pre-water campus.
Actual-material restoration and repeated application test passed; log:
`work/realism/test_water_restore.log`.

Unity finish succeeded: 2 remaining prefabs repaired, quality profiles applied,
materials imported, and scene saved. First images in `work/realism/unity_after`
show remaining foliage artifacts, sky cards and misplaced geometry. They are
NOT a successful visual acceptance result. The current transient diagnostic
uses cloned materials without normals/metallic maps or post-processing; it
saves no scene/material changes. Log: `work/realism/unity_diagnostic.log`.

The finish now uses CampusPropImporter's shared atmosphere-card classifier,
including veil/haze/godray, to avoid divergence from newer importer fixes.
Other tasks are actively exporting flora; preserve their changes and avoid
opening another Unity process on the same project.

## 2026-09-10 continuation

The multi-pass shading diagnostic completed successfully. `unity_after_no_batching/stadium.png`
removes the strong black/primary-colour corruption seen in the baseline. Disabling
normals/metallic maps and changing MSAA alone did not solve it. Campus_Mobile,
Campus_Balanced and Campus_High now have SRP batching disabled, and Profile()
reproduces this setting. Device frame rate has not yet been measured.

ApplyRenderCorrectionsBatch is running via `work/realism/run_render_corrections.py`.
It synchronizes URP blend state, removes remaining atmosphere cards from the
saved scene, and captures all three review views into `unity_after_corrected`.
Logs/report: `unity_corrections.log`, `unity_render_corrections.json`.
The priority wrapper resumes paused workers on completion or within 300 seconds.

Render corrections completed and saved on September 10. Three atmosphere
renderers were hidden. The corrected stadium image confirms removal of the
primary-colour corruption. The blue aerial image from camera reuse was invalid:
a fresh-camera capture of the SAME saved scene shows the campus. Corrected
review directory now uses that verified aerial image, with the invalid readback
retained under an explicit filename. Capture now allocates a camera per view;
that multi-view implementation still needs its own subsequent runtime check.
Remaining visible issues include floating geometry, foliage aliasing and distant
flat surfaces. Do not describe the campus as 100% photorealistic or finished.

## September 10: unsupported gates and west backdrop

The three fresh-camera captures in `work/realism/unity_after_camera_check`
completed successfully. Aerial no longer produces the all-blue readback.

Source investigation found two placement defects:
- W23 hid the deck at z=26 but kept `GW_X11_gate_*`. Removed these from the
  generator's keep list; surface finish hides them only if the supporting deck
  exists and is hidden. Geometry is retained for reversibility.
- `GW_FarHills_W` used +97 degrees about Blender Z, placing west hills in the
  eastern sea (bounds x=727..2352). Corrected to -97 degrees. The exported
  instance shares the `GW_FarHills_S` prefab; its centred placement was rotated
  by +194 degrees about Unity Y, including position and streaming-cell index.

Application/verification underway: `repair_gates_blender.py`,
`RepairUnsupportedGatesBatch`, logs `repair_gates_blender.log` and
`unity_grounding.log`. Original blend is retained before atomic replacement.

Unity grounding batch completed with exit 0. Saved three disabled gate objects
and rotated exactly one misplaced far-hills instance to x=-1537.11, z=199.82.
Reviewed actual `unity_after_grounded/stadium.png` and `aerial.png`: the upper-left
floating gate and the large pale offshore sheets are gone. Foliage aliasing,
mirror-like facade, exposed sea edge and additional floating flags remain.
`unity_after_grounded` contains three independently captured camera views.

Blender save completed successfully at 20:54, with previous finished scene
retained as `work/realism/campus_before_gate_repair.blend`. Current delivered
file is `blender_campus/campus_game_world_realistic.blend`. Follow-up selective
reload verifies the persisted three hidden gates and -97-degree west-hills
rotation; report `work/realism/grounding_blend_verified.json`.

## September 14: active Blender scene, foliage and metallic base colour

The September 10 surface pass is saved in both applications: 18 materials,
geometry leaves double-sided in Unity, reduced leaf gloss, satin facade
roughness, and explicit MSAA resolve plus SMAA on the review/main camera.
Device performance has not been measured. `unity_after_surfaces` contains all
three views. Thin foliage still aliases and additional floating flags remain.

Fixed the earlier library-style save: `campus_game_world_realistic.blend` is
now a normal main file with Scene (58,601 objects) active and Promenade camera.
Fresh load with `--disable-depsgraph-on-file-load` passed placement/material/
active-scene assertions (`active_campus_verified.json`). Use that supported
Blender flag for data-only maintenance; otherwise full scene evaluation can
stall startup for tens of minutes. Use save_as_mainfile for deliverable files,
not libraries.write, which can open an empty default scene.

The sky-reflection experiment made foliage excessively bright and did not fix
black facade blades. Its cubemap is diagnostic only; scene lighting was NOT
saved from that experiment.

Actual root cause of black facade: DIFFUSE/COLOR bake returns black for a fully
metallic BSDF. u_bake now exports Principled Base Color through emission (linked
inputs) or explicit linear-to-sRGB conversion (constant inputs). Regression
covers both paths and restoration of the original surface graph. The facade
was rebaked, imported, and visually verified in `unity_after_corrected_metal`:
black blades are now satin silver. The shared exporter fix prevents recurrence.
Scan found 29 additional fully metallic textures with RGB exactly zero;
repairing their base colours from the saved Blender materials is underway.

September 14 metal repair completed: 29 additional albedos regenerated from
source materials, non-black outputs verified, and identical files published to
export and Unity texture paths. Together with the facade this fixes 30 fully
metallic materials. Original PNGs retained in before_metal_rebake and
before_other_metal_albedos. Unity compilation/import/capture completed exit 0;
all three views are in `unity_after_metals_finished`. Visually reviewed stadium
and park: facade is now silver rather than black, smaller metal parts retain
colour. Remaining major issues: coarse/sparse plants, very flat lawn, hovering
flags/poles, exposed sea boundary and dramatic weather elements. No claim of
finished photorealism or verified mobile frame rate.

## September 14 evening: X23 coordinate frame and grounded club flags

Confirmed the apparent park poles were Dubai tower LED strips displaced by
local X/Z reversal in the X23 FBX geometry. Example: the source strip near
Blender (-683.8,59.5,56) appeared at Unity (533.4,56,-640.5). CampusMeshRotation
now adds 180 degrees about Unity Y for GW_X23_* source meshes, preserving their
centred manifest placements and FBX unit/ancestor transforms. Both prefab repair
and future prop import use it. Applied to 49 X23 prefabs, including collider
basis/bounds updates; second repair changed zero assets. Actual imported mesh
vertices now fall within 0.218 m of the expected strip centre (strip corners are
0.16 m from the centre on each horizontal axis). Report x23_placement_verified.
Reviewed unity_after_x23_placed/park.png: sky-high park strips are gone.

This correction is deliberately scoped to the proven X23 group. Other large
aggregate meshes may share the frame mismatch; they still need source-to-Unity
vertex checks before changing their basis. Do not claim all placement is fixed.

W1 approach flagpoles were hardcoded to start at z=24 despite being outside the
stadium roof footprint. g_w1_sport now uses ground_z for its 12 five-metre poles.
realism_surface.ground_club_flags samples the actual terrain mesh and moves each
existing pole together with its flag; tagged repeat runs make no further moves.
Saved 24 objects in Blender main file; normal-file reload passed active scene,
previous material/gate/hills and grounded-flag assertions (grounded_campus_verified).
Published their new heights to placements.json and the saved Unity scene with
preflight checks against old/new positions. Unity batch exit 0; reviewed
unity_after_grounded_flags/stadium.png and confirmed floating club flags gone.
Backups: campus_before_grounded_flags.blend, placements_before_grounded_flags.json.
Remaining realism work includes vegetation/ground density, weather, coast edge,
and audits of other aggregate model coordinate frames.

## September 14 late: broader prop-frame audit

Saved-flag verification was corrected to compare actual transformed mesh minima,
not object-origin height (some origins are centred). The stricter geometric
check passed on all 24 saved objects; grounded_campus_verified.json exists.

Audited three more generated prop meshes against source Blender vertices:
GW_Parking_Masts (168 samples), GW_Manholes (154), GW_X22_geo_met (206).
Median nearest-source distances before the frame correction were 0.189 m,
190.096 m and 209.950 m. With the 180-degree local Y correction they became
0.00086 m, 0.00712 m and 0.01118 m; 95th-percentile errors below 0.015 m.
This confirms the u_props FBX frame mismatch is shared beyond X23.

CampusMeshRotation now scopes the correction to Assets/Art/Campus/Props source
models instead of X23 names. Flora remains separate pending its own audit.
Repair uses persistent prefab assets when component migration is unnecessary,
updates collider/LOD bounds from transformed mesh bounds, and batches imports.
First unbatched run was stopped after partial safe saves because per-prefab
refresh was slow; idempotent rerun skips those already corrected. Full repair
and post-repair point audit are underway (unity_prop_frames.log).

Full generated-prop correction completed with exit 0. Batched rerun corrected
6,428 remaining prefab assets (earlier partial run and X23 were already done).
Post-repair source-point audit on the same saved scene now measures median
errors of 0.00086 m / 0.00712 m / 0.01118 m for parking masts / manholes /
X22 equipment. A further 180-degree rotation demonstrably restores the wrong
positions, so the saved current basis is the correct one. Before samples and
comparison are retained with _before suffixes; current report uses current_*
for the corrected geometry and corrected_* for the hypothetical extra rotation.
Fresh overall views are rendering to unity_after_aligned_world. Flora FBX is
explicitly excluded until independently audited; this is the next important
coordinate consistency check for canopy/trunk alignment.

Aligned-world capture completed with exit 0; stadium, aerial and park images
are in work/realism/unity_after_aligned_world. All three visually inspected.
Park no longer contains misplaced X23 tower strips. Vegetation still sparse;
next audit compares local source vertices for three unthinned flora trunks
(GW_SAP_PalmTrunkP, JGL_Wall_PalmTrunks, Trees_Bark). No flora mutation yet.

Flora audit also confirms the 180-degree local Y mismatch on three independently
exported, unthinned trunk prototypes. Nearest source median errors before:
0.70947 m / 17.14274 m / 9.73117 m; with correction: 0.000079 m /
0.002452 m / 0.001105 m. Reports flora_frame_*_before preserve baseline.
CampusMeshRotation now also converts Assets/Art/Campus/Flora/ and a bounded
flora-only repair updates prefab transforms and collider/LOD bounds.

Flora repair completed exit 0: all 74 prefab assets corrected. Saved-prefab
post-repair audit passed for all three probes (1,028 sampled vertices): median
nearest-source distances 0.0000794 m, 0.0024542 m, 0.0011057 m. This verifies
local mesh conversion; it does not claim canopy density or every scene
instance was measured. New park capture pending in unity_after_aligned_flora.

New park capture written and visually inspected: unity_after_aligned_flora/park.png.
Canopy/trunk orientation and aggregate placement now follow Blender. Remaining
visual issues include sparse simplified crowns, uniform ground with stretched
texture, daylight lightning and angular fountain jets. Coordinate correction
is not a claim of photoreal completion. No new full Blender render performed.

## September 17 continuation — canopy and clear weather
ClearWeatherAndInspectCanopiesBatch completed exit 0. Saved MainMapScene with
12 static lightning strike meshes (core+halo, 24 root/LOD nodes) disabled.
Static importer now excludes GW_Bolt_Core_/GW_Bolt_Halo_ material geometry;
Blender animated sources remain intact. Both park renders inspected:
unity_after_clear_weather and unity_after_canopy_lod0. Forced 367 nearby
LODGroups to LOD0 only for diagnostic render, not saved; this barely changed
the central sparse birch. Current quality Ultra, lodBias 2.
Imported leaf cards/photoscan shrubs still had one-sided culling. Finishing
predicate extended to exact related material families; alpha and roughness
settings preserved. Actual material update/verification pending.
Old embedded library Birch sweep was discarded as calibration evidence:
962,440 source triangles versus current campus/export 1,438,827. Exact campus
GW_SAP_Birch source is being measured instead; no geometry change yet.

Canopy material finishing completed and was visually inspected; 16 materials
now use Cull0 with unchanged AlphaClip/Cutoff/Surface. Clear-weather state was
verified after reopening scene. Run exited 0. Screenshot: unity_after_canopy_finished.

Exact birch extraction: material drivers caused library append to expand the
entire campus scene graph. Stopped two read-only diagnostics, loaded the source
with --disable-depsgraph-on-file-load, copied tree.003 mesh and replaced only
its diagnostic material graphs. Canonical Blender file was not modified.
Isolated mesh exact_birch_mesh.blend has 1,438,827 triangles matching manifest.
Source-controlled crown comparison (wood unreduced): source frame coverage
0.12553; cap6 0.09533; cap8 0.12393; cap10 0.12563. Adopt cap8 only for
GW_FV2_Birch_Leaf; all other species retain default6; explicit --grow-cap wins.
Source measurements are not final LOD performance measurements.

Re-exported exact mesh to birch_export; all three LOD budgets unchanged at
30,519 / 8,780 / 2,414 triangles. Compared both FBXs after fresh imports:
all bark vertices match exactly in all LODs (9,472 / 2,960 / 903 vertices),
confirming no trunk, placement or axis change. Exported FBX and Unity copy
updated with backups in before_birch_canopy; Unity verification/capture pending.

Birch final Unity validation completed exit 0. All 281 scene instances use the
updated prefab, material bindings valid, LOD triangle counts unchanged. Bounds
recomputed after geometry import. Park screenshot unity_after_birch_canopy/park.png
was visually inspected. Broad park-view improvement is subtle; the view still
has other sparse tree species, uniform grass and angular fountain jets. No
claim of full photorealism or measured device performance. Original Blender
high-detail tree geometry is intact; this pass corrects the realtime export.

## September 18 — lawn material
Visually inspected existing TerrainLayers/grass_albedo.jpg: moss/gravel aerial
surface, selected by generic grass filename matching. Inspected existing
Assets/Art/PBR/Grass004/Color.jpg: short grass appropriate for campus lawns.
Added CampusTerrainImporter.FinishLawnLayer, called on future imports as well
as the existing saved grass layer. It uses Grass004 color + matched normal,
2m tiling, normal strength0.45, smoothness0.08, metallic0. Other biome layers
and terrain paint data untouched. Existing source texture imports have correct
sRGB/normal types and mipmaps. FinishLawnBatch saves layer, checks it is used
by active scene terrain, records detail settings and captures park. Pending
verification/render in work/realism/unity_after_lawn.

Lawn park render produced and visually inspected: work/realism/unity_after_lawn/park.png.
Moss/gravel blotches replaced by finer, lighter short-grass surface. Saved layer
is assigned to CampusTerrain; 6 detail prototypes, detail distance80m, density1,
foliage enabled. Surface still appears planar at this viewing distance; no
claim that individual grass blade geometry or detail prototypes were repaired.
Relevant scripts pass git diff --check; Unity compilation and rendering passed.

## Ground cover continuation — Unity license blocked
Added read-only InspectGroundCoverBatch to inspect actual terrain prototypes,
root/mesh transforms, renderer material shaders, Validate result and 64x64
near-camera density region. Could not execute or compile it: Unity failed
before project load with exit198 and "No valid Unity Editor license found."
Opened Unity Hub and retried once; same failure, com.unity.editor.headless
entitlement unavailable. User must restore a valid Unity license; no bypass.

Independent Blender FBX inspection completed successfully for GrassDry,
GN_Lush and Reed. Files contain geometry and expected material names. GrassDry
is0.20025m high, Reed2.03381m, GN_Lush spansZ -0.67114..0.84859m.
Data: work/realism/cover_fbx_inspection.json. This does not establish how Unity
terrain instancing consumes imported transforms/materials. No ground-cover
asset or scene edits made in this continuation, and no new render produced.
Next: once licensing is restored run run_ground_cover_audit.py, then repair
only what its actual Unity report proves (axis baking, root mesh, materials,
instancing, density or placement). Current best park remains unity_after_lawn.

## Blender fountain refinement while Unity is unavailable
Unity retry still fails licensing (exit198), so ground-cover audit remains
unexecuted; no Unity scene/export changes claimed in this continuation.

Added blender_campus/fountain_realism.py, invoked from realism_surface.apply.
Two fountains SE/PROM now have six continuous ballistic streams, with radius
varying by constant flow/speed. Original angular two-cone jets replaced by
32 longitudinal segments x8 sides, closed caps. Added four shallow tier-water
meshes using the existing water material. Moved animated impact rings onto
lower tier water, retaining animation drivers and reducing ring mesh scale
once. Version2 also rebuilds 14/36-sided bowl geometry at96/128 sides and adds
small3-segment bevels; positions/radii/heights and source materials retained.

Saved canonical campus_game_world_realistic.blend with normal save_as_mainfile,
compress=True,relative_remap=False, mtime concurrent-write guard and hardlink
backup work/realism/campus_before_fountain_flow.blend. Active scene58605objects,
original Promenade camera. Geometry checks include closed jet edges, finite
coordinates, ballistic apex4.4*scale, impact height and repeat-apply no-op.
Version1 saved/reloaded successfully; version2 saved, fresh verification underway.

Review uses geometry extracted from the actual source before/after, under
identical studio lights with neutral stone/blue surface overrides. It is a
shape comparison, NOT the final campus lighting/water-material render. Files:
fountain_review_geometry.json, fountain_flow_before.png, fountain_flow_after.png.
Canonical authored water and stone materials were not replaced by these review
materials. Unity FBXs for these fountains remain at prior version until an
actual Unity reimport/render can be validated after license restoration.

Version2 fresh-file verification and both geometry-review renders finished
successfully. Before/after images visually inspected; smoother jet arcs and
round rims are visible. Canonical scene58605objects and Promenade camera
confirmed. Both scripts exited0; Python compilation and diff whitespace checks passed.

## Dedicated fountain stone
Confirmed original GW_MarbleWalk uses XY-flat Object-space photo mapping and
a tangent-space normal image. Rebuilt round fountain meshes have no UVs; that
normal path is not appropriate. Photo is a weathered tile floor, shared with
walkways. Added finish_fountain_stone in fountain_realism.py, invoked from
realism_surface.apply. Four basin/tier objects now use RC_Fountain_HonedStone,
a dedicated clone preserving existing downstream source shader connections.
World-position3D noise gives metre-based pale cast-stone color variation,
roughness0.40..0.56 and0.0012m bump distance at0.22strength. Replaced the tile
albedo feed and tangent NormalMap path while retaining downstream links. Shared
walkway material unchanged (node count checked); actual source has0 node-tree
drivers, copied driver list unchanged. Two source water materials unchanged.

Saved canonical Blend with normal save, compressed, no path remap, mtime guard,
backup campus_before_fountain_stone.blend. Fresh-file verification passed:
58605objects, Promenade camera, exactly4stone users, no repeat modifications.
Review library contains isolated animation-frozen copies of the actual stone,
GW_Jet_Water and GW_Cascade_Water materials. Studio material review rendering
as fountain_stone_detail.png; it is not a full campus lighting render or a
Unity result. No Unity export modification made for this material pass.

## 2026-09-19 — recessed fountain basins and clear water (flow v3)
The real-material studio render fountain_stone_detail.png revealed milky,
striped water and confirmed the original main pool sat above a solid stone
cylinder. Replaced basin and tier plates with closed stone shells containing
recessed floors and inner walls. Outer footprint and rim heights retained.
Main water is 0.18 m below the rim, tier water 0.08 m below the rim; water volumes
sit above the stone floors. Updated ballistic endpoints and splash heights.
Both fountain jets and pool surfaces use dedicated RC_Fountain_ClearWater:
Principled transmission 1, IOR 1.333, roughness .055, subtle 3D ripple bump.
Shared GW_Jet_Water/GW_Cascade_Water and unrelated features are untouched.
This dedicated material currently has static procedural ripples.
Version3 migration remains idempotent through realism_surface.apply.
Canonical source saved normally with compressed save, path remap disabled,
mtime guard and hardlink backup campus_before_fountain_cavities.blend.
Objects:58605. Save script checks jet manifold edges and ballistic endpoints.
Fresh-file verification script: work/realism/verify_fountain_cavities.py.
Studio render: fountain_water_recessed.png (rendering at time of this note).
Unity source exports unchanged; license remains blocked, no Unity validation.
Fresh reload completed successfully: both verification scripts passed, scene
Scene,58605objects,GW_Cam_Promenade. All six edited mesh types per fountain
have exactly two faces per edge; water/rim clearances and jet landing heights
confirmed, repeat finishing produces no changes. Python compile passed.
Render completed113.6s and was visually inspected: white streaks gone, jets
transparent, rim clearance visible and lower stems visible through water.
This remains a studio detail, not proof of whole-campus photorealism. Further
work can improve impact ripples, wet stone transition and contextual lighting;
all current procedural water micro-ripples are static. Unity still unvalidated.

## 2026-09-19 — Unity license recovered; ground-cover repair underway
A fresh Unity launch now successfully resolves its entitlement (prior exit198
block no longer applies). InspectGroundCoverBatch compiled and ran exit0.
Report ground_cover_inspection.txt: all six prototypes validate, meadow density
sum53019 in64x64cells near park camera, but each FBX root rotates270.02deg X.
Raw mesh Y is horizontal Blender Y; height is in raw mesh Z. Material is URP/Lit.
Existing exported grass material has Cull2 and GPU-instancing flag0.
Added CampusGroundCoverFinish.cs: bakes full imported mesh transform into a
separate mesh asset, shifts minY to0, transforms normals/tangents, retains
vertex/triangle counts and PBR maps. Dedicated two-sided, instancing-enabled
materials and identity-root prefabs in GroundCover/Prepared. Existing density
maps, biome choices, size ranges and raw FBXs retained. Importer calls Prepare
for future imports. FinishGroundCoverBatch captures same park view before and
after, backs up terrain, checks all six density arrays unchanged and idempotency.
Batch render/validation in progress; do not claim visual success until inspected.
First repair batch completed exit0, identity roots/topology/density checks pass,
but inspected before/after still showed nearly bare grass. Continued diagnosis:
1. FBX embedded URP materials have no BaseMap; now Resolve exact canonical baked
   material under Assets/Art/Campus/Materials rather than copying placeholders.
2. ComputeDetailInstanceTransforms reports ONLY6 meadow instances in the camera's
   26.56m square patch. Terrain detailScatterMode=CoverageMode, density1,
   targetCoverage1. u_detail.py writes absolute counts0..14, not coverage0..255.
Added explicit InstanceCountMode to importer and safe existing-data migration:
validate every count0..16, snapshot all six maps, change mode, restore counts.
Post-migration check compares actual Unity instance transforms with authored sum
in camera patch. Run unity_cover_counts.log in progress. Original evidence kept
in ground_cover_transforms_coverage_mode.txt. No success claim before render.
Count migration succeeded in unity_cover_counts_retry.log (exit0). Camera
patch authored sum3279 == ComputeDetailInstanceTransforms count3279 (previously6).
All six density maps unchanged, mode InstanceCountMode, prepared roots grounded,
repeat migration no-op. The first counts launch was blocked by a transient
CrowdSimulator duplicate OnDisable during concurrent edits; that file was
already corrected by its owner, no edits from this task. Retried successfully.
Actual park render now has visible full grass. Visual review found strong
blue/white highlights: original baked grass smoothness.72 is too glossy.
Dedicated detail smoothness now.18; source shared material unchanged.
Roughness pass rendering in unity_cover_roughness.log. Intermediate glossy
render retained at unity_after_cover_glossy/park.png, not presented as final.
Final roughness batch exited0 (unity_cover_roughness.log). Actual render
unity_after_cover_finished/park.png visually inspected: green volumetric grass
is now visible without the previous icy blue/white glints. Dedicated materials
have Cull0, instancing1, smoothness.18 and canonical baked BaseMap. This run
freshly reopened the saved terrain and confirmed mode already InstanceCountMode,
all prepared roots persisted, all six maps unchanged, repeatChanges0. Exact
camera-patch count remains3279. Source Blender and raw FBX meshes unchanged.
Final generator integration: CampusDetailImporter sets InstanceCountMode and
uses CampusGroundCoverFinish.Prepare for every imported cover model. Backups
in work/realism/before_ground_cover. Compile and batch validation passed; no
runtime FPS claim. Remaining visible issues include sparse tree canopies,
distant landscape, biome prototype fallback choices and fountain changes still
only in Blender (Unity license now works, so they can finally be transferred).

## 2026-10-05 — oak crown export refinement
Resumed from current source/assets; latest park render still has sparse crowns.
Identified nearby tree prefab as procedural oak ('tree', GW_FV2_Oak_Leaf).
Extracted exact mesh from canonical realistic campus to exact_oak_mesh.blend,
stripping scene-linked material graphs in isolated review only. Canonical source
not modified. Source1,513,228triangles. Fixed-source-camera silhouette calibration
with original woody geometry retained (not final export LOD budgets):
source coverage.302389; cap6 .262282; cap7.5 .302418; cap8 .313832.
Selected oak-specific leaf-growth cap7.5 in u_flora.py; other species unchanged.
Explicit --grow-cap remains authoritative. Exact mesh export completed and
retained LOD triangle budgets30112/9120/2553. verify_oak_fbx.py imported old/new
FBXs and found zero nearest-vertex deviation for bark at all three LODs.
Scripts: extract_exact_oak.py, sweep_exact_oak.py, reexport_oak.py,
verify_oak_fbx.py; report oak_geometry_verified.json. Python compile passed.
FinishOakCanopyBatch captures park before copy, backs up old Unity/export FBX,
imports new file, repairs prefab frame, checks all LOD counts/materials, updates
LOD bounds and captures park after fresh scene open. Currently running;
no visual success claim before inspection. Backups: before_oak_canopy.
Unity batch completed exit0. oak_unity_verified.json confirms338 scene instances,
LOD budgets30112/9120/2553 and both expected materials. Before and after park
renders inspected at unity_after_oak_before/park.png and unity_after_oak_canopy/
park.png: the central oak crown is visibly fuller. Render lighting differs from
September's saved image, so use this same-run before/after comparison only.
Checked oak leaf material: nonmetallic mask, green photographic albedo, Cull0,
normal map, roughness setup and texture references intact. Remaining dark backlit
leaf surfaces need proper thin-leaf transmission; did not blindly brighten the
albedo or activate the existing unverified SubsurfaceFoliage shader. Crown
coverage measurement is one fixed view with original wood, not proof of all-view
photorealism; enlarged clusters remain an export approximation. Source campus
Blender meshes unchanged; game FBX and prefab updated with backups. All export
checks, unchanged bark geometry checks, Unity LOD/material checks and render
completed. Python compilation passed. No claim of measured FPS improvement.
