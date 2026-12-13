import json
import math
import bmesh
import bpy
from mathutils import Matrix, Vector
import numpy as np

print("=== STARTING COMPLETE TOP-TIER PHOTOREALISM RECODE ===")

hum = bpy.data.objects["MBLab_human_male"]
skel = bpy.data.objects["MBLab_skeleton_muscle_fk"]
scene = bpy.context.scene

# ==============================================================================
# 1. REBUILD ATHLETIC_BODY SHAPE KEY (MASCULINE FACE & OLYMPIC SPRINTER MUSCULATURE)
# ==============================================================================
print("--- 1. Rebuilding Athletic_Body Shape Key ---")
with open("/Users/pavelnovosad/Desktop/Test/mblab_assets/m_ca01_morphs.json") as f:
  m_ca = json.load(f)
with open(
    "/Users/pavelnovosad/Desktop/Test/mblab_assets/human_male_morphs.json"
) as f:
  hm = json.load(f)

basis_kb = hum.data.shape_keys.key_blocks["Basis"]
ath_kb = hum.data.shape_keys.key_blocks["Athletic_Body"]

# Start from fresh Basis coordinates
coords = np.array([v.co for v in basis_kb.data], dtype=np.float32)
N = len(coords)

# Face & Head Morphs Recipe (masculine, defined, non-anime)
mca_recipe = {
    "Jaw_Angle_min": 0.65,  # strong square gonial jaw angle
    "Jaw_ScaleX_max": 0.42,  # wider masculine jaw
    "Jaw_Prominence_max": 0.30,  # jaw definition
    "Chin_SizeX_max": 0.38,  # broad chin
    "Chin_Prominence_max": 0.28,  # forward chin projection
    "Chin_Tone_max": 0.35,  # lean chiseled chin
    "Cheeks_Zygom_max": 0.35,  # prominent cheekbones
    "Cheeks_Mass-Tone_max-max": 0.42,  # low bodyfat facial definition
    "Cheeks_InfraVolume_min": 0.22,  # slight sub-zygomatic hollow
    "Eyebrows_Angle_min": 0.52,  # horizontal masculine brow ridge
    "Eyebrows_Ridge_max": 0.38,  # supraorbital torus projection
    "Eyes_OuterPosZ_min": 0.35,  # eliminates stylized upward eye tilt
    "Eyes_TypeHooded_max": 0.28,  # masculine athletic hooded eyelids
    "Nose_BridgeSizeX_max": 0.26,  # solid straight nose bridge
    "Nose_BaseSizeX_max": 0.16,
    "Mouth_LowerlipVolume_max": 0.24,  # natural athletic lips
    "Mouth_UpperlipVolume_max": 0.20,
    "Mouth_SizeX_max": 0.18,  # proportional mouth width
    "Forehead_Temple_max": 0.22,
}

# Body & Muscle Morphs Recipe (High Tone & Definition, NO balloon arm girth!)
hm_recipe = {
    "Head_Size_max": 0.14,  # proportional head
    "Head_SizeX_max": 0.18,  # wider cranium
    "Torso_Mass-Tone_max-max": 0.72,  # chiseled pectorals and lats
    "Torso_Vshape_max": 0.45,  # athletic V-taper
    "Chest_SizeX_max": 0.30,  # broad chest
    "Chest_Girth_max": 0.20,
    "Abdomen_Mass-Tone_max-max": 0.82,  # deep 6-pack abs & serratus
    "Shoulders_Mass-Tone_max-max": 0.65,  # capped 3D deltoids
    "Arms_UpperarmMass-UpperarmTone_max-max": 0.55,  # defined bicep/tricep
    "Arms_ForearmMass-ForearmTone_max-max": 0.50,  # vascular forearms
    "Wrists_Size_max": 0.25,  # athletic wrists
    "Pelvis_GluteusMass-GluteusTone_max-max": 0.65,
    "Legs_UpperlegsMass-UpperlegsTone_max-max": 0.72,  # quad sweep
    "Legs_LowerlegsMass-LowerlegsTone_max-max": 0.70,  # sprinter calves
    "Legs_KneeProminence_max": 0.25,
    "Neck_Mass-Tone_max-max": 0.42,  # athletic trapezius
    "Neck_TrapeziousSize_max": 0.38,
}

total_deltas = np.zeros_like(coords)

for morph_name, weight in mca_recipe.items():
  if morph_name in m_ca:
    for vi, dx, dy, dz in m_ca[morph_name]:
      if vi < N:
        total_deltas[vi, 0] += dx * weight
        total_deltas[vi, 1] += dy * weight
        total_deltas[vi, 2] += dz * weight

for morph_name, weight in hm_recipe.items():
  if morph_name in hm:
    for vi, dx, dy, dz in hm[morph_name]:
      if vi < N:
        total_deltas[vi, 0] += dx * weight
        total_deltas[vi, 1] += dy * weight
        total_deltas[vi, 2] += dz * weight

# Apply anatomical deltas to coords
coords += total_deltas

# Add subtle anatomical superficial vein ridges and tendon grooves
for i in range(N):
  co = coords[i]
  # Forearm superficial cephalic & radial veins (|x| in [0.42, 0.62], z in [1.25, 1.48])
  if 0.40 < abs(co[0]) < 0.64 and 1.25 < co[2] < 1.48:
    dist_v = math.sin((co[0] * 35.0 + co[2] * 20.0) * math.pi)
    if dist_v > 0.85:
      # Subtle 1.2 mm raised subcutaneous vein
      vein_h = (dist_v - 0.85) / 0.15 * 0.0012
      coords[i, 1] -= vein_h

# Write coordinates directly to Athletic_Body
ath_kb.data.foreach_set("co", coords.ravel())
ath_kb.value = 1.0
hum.data.update()
print("Athletic_Body shape key successfully rebuilt with true anatomy!")

# ==============================================================================
# 2. REBUILD ATHLETIC SHORTS WITH RAZOR-CLEAN BISECTION & REST-POSE WAIST_UV
# ==============================================================================
print("--- 2. Rebuilding Athletic Shorts ---")
sh = bpy.data.objects["Athletic_Shorts"]
new_mesh = hum.data.copy()
new_mesh.name = "Athletic_Shorts_Mesh_TopRealism"
sh.data = new_mesh

if new_mesh.shape_keys:
  sk_coords = [ath_kb.data[i].co.copy() for i in range(len(new_mesh.vertices))]
  sh.shape_key_clear()
  for i, v in enumerate(new_mesh.vertices):
    v.co = sk_coords[i]

bm = bmesh.new()
bm.from_mesh(new_mesh)

# Delete non-skin and out-of-range faces
del_f = [
    f
    for f in bm.faces
    if f.material_index != 6
    or not (0.68 <= sum(v.co.z for v in f.verts) / len(f.verts) <= 1.08)
]
bmesh.ops.delete(bm, geom=del_f, context="FACES")

# Planar bisect at Z = 1.032 (waistband)
geom_all = bm.verts[:] + bm.edges[:] + bm.faces[:]
bmesh.ops.bisect_plane(
    bm,
    geom=geom_all,
    dist=0.0001,
    plane_co=(0, 0, 1.032),
    plane_no=(0, 0, 1),
    clear_outer=True,
    clear_inner=False,
)

# Planar bisect at Z = 0.730 (leg hems)
geom_all = bm.verts[:] + bm.edges[:] + bm.faces[:]
bmesh.ops.bisect_plane(
    bm,
    geom=geom_all,
    dist=0.0001,
    plane_co=(0, 0, 0.730),
    plane_no=(0, 0, 1),
    clear_outer=False,
    clear_inner=True,
)

for f in bm.faces:
  f.material_index = 0
  f.smooth = True

bm.normal_update()
bm.to_mesh(new_mesh)
bm.free()

new_mesh.materials.clear()
new_mesh.materials.append(bpy.data.materials["Athletic_Shorts_Mat"])
sh.data = new_mesh

# Create Waist_UV for perfectly level waistband stripe
uv_rest = sh.data.uv_layers.get("Waist_UV")
if uv_rest is None:
  uv_rest = sh.data.uv_layers.new(name="Waist_UV")
for poly in sh.data.polygons:
  for li, vi in zip(poly.loop_indices, poly.vertices):
    vco = sh.data.vertices[vi].co
    uv_rest.data[li].uv = (vco.x + 0.5, vco.z)

mat_sh = bpy.data.materials["Athletic_Shorts_Mat"]
nt_sh = mat_sh.node_tree
uv_node = nt_sh.nodes.get("WaistUVNode")
if uv_node is None:
  uv_node = nt_sh.nodes.new("ShaderNodeUVMap")
  uv_node.name = "WaistUVNode"
uv_node.uv_map = "Waist_UV"
nt_sh.links.new(
    uv_node.outputs["UV"], nt_sh.nodes["Separate XYZ"].inputs["Vector"]
)
nt_sh.links.new(
    nt_sh.nodes["Separate XYZ"].outputs["Y"], nt_sh.nodes["Math"].inputs[0]
)
nt_sh.nodes["Math"].inputs[1].default_value = 1.023
nt_sh.nodes["Math.002"].inputs[1].default_value = 0.0032
print("Athletic Shorts rebuilt with razor-clean bisection!")

# ==============================================================================
# 3. UPGRADE SKIN SHADER: DIRECT PBR RANDOM_WALK_SKIN PRINCIPLED BSDF (4K MAPS)
# ==============================================================================
print("--- 3. Upgrading Skin Shader to Direct PBR RANDOM_WALK_SKIN ---")
mat_skin = bpy.data.materials["MBLab_skin3"]
nt_skin = mat_skin.node_tree
nt_skin.nodes.clear()

out_node = nt_skin.nodes.new("ShaderNodeOutputMaterial")
out_node.location = (600, 0)

pbsdf = nt_skin.nodes.new("ShaderNodeBsdfPrincipled")
pbsdf.name = "PhotorealSkin_PBSDF"
pbsdf.location = (200, 0)

# Connect BSDF to Surface Output
nt_skin.links.new(pbsdf.outputs["BSDF"], out_node.inputs["Surface"])

# 4K Texture Images
tex_dir = "/Users/pavelnovosad/Desktop/Test/mblab_assets/textures/"

tex_alb = nt_skin.nodes.new("ShaderNodeTexImage")
tex_alb.name = "Tex_Albedo_4K"
tex_alb.image = bpy.data.images.load(
    tex_dir + "athlete_skin_albedo_4k.png", check_existing=False
)
tex_alb.image.colorspace_settings.name = "sRGB"
tex_alb.location = (-400, 200)

tex_rough = nt_skin.nodes.new("ShaderNodeTexImage")
tex_rough.name = "Tex_Roughness_4K"
tex_rough.image = bpy.data.images.load(
    tex_dir + "athlete_skin_roughness_4k.png", check_existing=False
)
tex_rough.image.colorspace_settings.name = "Non-Color"
tex_rough.location = (-400, -100)

tex_bump = nt_skin.nodes.new("ShaderNodeTexImage")
tex_bump.name = "Tex_Bump_4K"
tex_bump.image = bpy.data.images.load(
    tex_dir + "athlete_skin_bump_4k.png", check_existing=False
)
tex_bump.image.colorspace_settings.name = "Non-Color"
tex_bump.location = (-700, -400)

tex_disp = nt_skin.nodes.new("ShaderNodeTexImage")
tex_disp.name = "Tex_MuscleDisp_4K"
tex_disp.image = bpy.data.images.load(
    tex_dir + "athlete_muscle_disp_4k.png", check_existing=False
)
tex_disp.image.colorspace_settings.name = "Non-Color"
tex_disp.location = (-700, -700)

# Chained Bump Nodes
bump_macro = nt_skin.nodes.new("ShaderNodeBump")
bump_macro.name = "Bump_MuscleMacro"
bump_macro.inputs["Strength"].default_value = 0.35
bump_macro.inputs["Distance"].default_value = 0.0030
bump_macro.location = (-350, -600)
nt_skin.links.new(tex_disp.outputs["Color"], bump_macro.inputs["Height"])

bump_micro = nt_skin.nodes.new("ShaderNodeBump")
bump_micro.name = "Bump_EpidermalMicro"
bump_micro.inputs["Strength"].default_value = 0.42
bump_micro.inputs["Distance"].default_value = 0.0014
bump_micro.location = (-100, -450)
nt_skin.links.new(tex_bump.outputs["Color"], bump_micro.inputs["Height"])
nt_skin.links.new(bump_macro.outputs["Normal"], bump_micro.inputs["Normal"])
nt_skin.links.new(bump_micro.outputs["Normal"], pbsdf.inputs["Normal"])

# Connect Albedo & Roughness
nt_skin.links.new(tex_alb.outputs["Color"], pbsdf.inputs["Base Color"])
nt_skin.links.new(tex_rough.outputs["Color"], pbsdf.inputs["Roughness"])

# Physically-based Skin Subsurface Scattering parameters
pbsdf.subsurface_method = "RANDOM_WALK_SKIN"
pbsdf.inputs["Subsurface Weight"].default_value = 0.36
pbsdf.inputs["Subsurface Scale"].default_value = 0.0035  # 3.5 mm scatter
pbsdf.inputs["Subsurface Radius"].default_value = (1.0, 0.35, 0.18)
pbsdf.inputs["Subsurface Anisotropy"].default_value = 0.82
pbsdf.inputs["Subsurface IOR"].default_value = 1.40
pbsdf.inputs["Specular IOR Level"].default_value = 0.52
pbsdf.inputs["Coat Weight"].default_value = (
    0.06  # natural fresh athletic sheen
)
pbsdf.inputs["Coat Roughness"].default_value = 0.20
print("PBR RANDOM_WALK_SKIN shader successfully established!")

# ==============================================================================
# 4. POLISH EYE CORNEA & IRIS SHADERS
# ==============================================================================
print("--- 4. Polishing Eye Cornea & Iris ---")
mat_cornea = bpy.data.materials["MBlab_cornea"]
bsdf_cornea = mat_cornea.node_tree.nodes["Principled BSDF"]
bsdf_cornea.inputs["Subsurface Scale"].default_value = (
    0.0  # Crystal-clear transparency
)
bsdf_cornea.inputs["Roughness"].default_value = 0.001
bsdf_cornea.inputs["Transmission Weight"].default_value = 1.0
bsdf_cornea.inputs["IOR"].default_value = 1.376
bsdf_cornea.inputs["Specular IOR Level"].default_value = 0.55

mat_iris = bpy.data.materials["MBLab_Iris_V4"]
mat_iris.node_tree.nodes["eyes_value"].outputs[0].default_value = 1.20
mat_iris.node_tree.nodes["eyes_saturation"].outputs[0].default_value = 1.08
mat_iris.node_tree.nodes["eyes_iris_mix"].outputs[0].default_value = 1.0
print("Eyes polished with crystal-clear optics!")

# ==============================================================================
# 5. GENERATE TRUE 3D PARTICLE HAIR & 3D EYEBROWS WITH PRINCIPLED HAIR BSDF
# ==============================================================================
print("--- 5. Generating True 3D Particle Hair & 3D Eyebrows ---")

# Clean up any existing hair/eyebrow objects
for obj_name in [
    "Athlete_Hair",
    "Athlete_Eyebrows",
    "Athlete_Scalp_Emitter",
    "Athlete_Eyebrows_Emitter",
]:
  if obj_name in bpy.data.objects:
    bpy.data.objects.remove(bpy.data.objects[obj_name], do_unlink=True)

# Shared Hair Shader
mat_hair_bsdf = bpy.data.materials.get("Athletic_Hair_Principled")
if mat_hair_bsdf is None:
  mat_hair_bsdf = bpy.data.materials.new("Athletic_Hair_Principled")
mat_hair_bsdf.use_nodes = True
hn = mat_hair_bsdf.node_tree.nodes
hn.clear()
h_out = hn.new("ShaderNodeOutputMaterial")
h_bsdf = hn.new("ShaderNodeBsdfHairPrincipled")
h_bsdf.parametrization = "MELANIN"
h_bsdf.inputs["Melanin"].default_value = 0.82  # Dark espresso/black hair
h_bsdf.inputs["Melanin Redness"].default_value = 0.22
h_bsdf.inputs["Roughness"].default_value = 0.28
h_bsdf.inputs["Radial Roughness"].default_value = 0.32
h_bsdf.inputs["Coat"].default_value = 0.15
h_bsdf.inputs["IOR"].default_value = 1.55
mat_hair_bsdf.node_tree.links.new(
    h_bsdf.outputs["BSDF"], h_out.inputs["Surface"]
)

# Identify clean scalp polygons on hum
clean_scalp_verts = set()
for i, v in enumerate(ath_kb.data):
  c = v.co
  if c.z < 1.66:
    continue
  if c.y > 0.01:
    if c.z >= 1.66 and abs(c.x) <= 0.076:
      clean_scalp_verts.add(i)
  elif c.y > -0.06:
    if abs(c.x) <= 0.080 and c.z >= 1.69:
      clean_scalp_verts.add(i)
  elif c.y > -0.112:
    if c.z >= 1.745 and abs(c.x) <= 0.070:
      clean_scalp_verts.add(i)
    elif c.z >= 1.715 and 0.055 <= abs(c.x) <= 0.078:
      clean_scalp_verts.add(i)

scalp_faces = [
    p
    for p in hum.data.polygons
    if all(vi in clean_scalp_verts for vi in p.vertices)
]
print(f"Extracted {len(scalp_faces)} scalp emitter polygons.")

# Build Scalp Emitter Object
bm_scalp = bmesh.new()
vert_map = {}
for p in scalp_faces:
  for vi in p.vertices:
    if vi not in vert_map:
      vert_map[vi] = bm_scalp.verts.new(ath_kb.data[vi].co)
  bm_scalp.faces.new([vert_map[vi] for vi in p.vertices])
bm_scalp.normal_update()

scalp_mesh = bpy.data.meshes.new("Scalp_Emitter_Mesh")
bm_scalp.to_mesh(scalp_mesh)
bm_scalp.free()

scalp_obj = bpy.data.objects.new("Athlete_Scalp_Emitter", scalp_mesh)
bpy.context.collection.objects.link(scalp_obj)
scalp_obj.data.materials.append(mat_hair_bsdf)

# Armature modifier so hair deforms with head
arm_scalp = scalp_obj.modifiers.new(name="Armature", type="ARMATURE")
arm_scalp.object = skel
for vg in hum.vertex_groups:
  s_vg = scalp_obj.vertex_groups.new(name=vg.name)
  for old_vi, bm_v in vert_map.items():
    try:
      w = vg.weight(old_vi)
      s_vg.add([bm_v.index], w, "REPLACE")
    except Exception:
      pass

# Hair Particle System on Scalp
ps_scalp_mod = scalp_obj.modifiers.new(name="ScalpHair", type="PARTICLE_SYSTEM")
ps_scalp = scalp_obj.particle_systems["ScalpHair"]
pset_s = ps_scalp.settings
pset_s.type = "HAIR"
pset_s.count = 8000
pset_s.hair_length = 0.011  # 1.1 cm athletic buzzcut
pset_s.child_type = "INTERPOLATED"
pset_s.rendered_child_count = 18  # 144,000 dense athletic hair strands
pset_s.clump_factor = 0.30
pset_s.roughness_endpoint = 0.0018
pset_s.use_strand_primitive = True
pset_s.use_hair_bspline = True
pset_s.hair_step = 4
pset_s.material = 1

# Make emitter invisible in render
scalp_obj.show_only_shape_key = False
scalp_obj.visible_camera = False  # only render strands

print("Scalp hair particle system successfully created!")

# Build Eyebrows Emitter Object on Supraorbital Ridge
brow_verts_set = set()
for i, v in enumerate(ath_kb.data):
  c = v.co
  if 0.014 <= abs(c.x) <= 0.058 and c.y < -0.115 and 1.724 <= c.z <= 1.744:
    brow_verts_set.add(i)

brow_faces = [
    p
    for p in hum.data.polygons
    if all(vi in brow_verts_set for vi in p.vertices)
]
print(f"Extracted {len(brow_faces)} eyebrow emitter polygons.")

bm_brow = bmesh.new()
bvert_map = {}
for p in brow_faces:
  for vi in p.vertices:
    if vi not in bvert_map:
      bvert_map[vi] = bm_brow.verts.new(ath_kb.data[vi].co)
  bm_brow.faces.new([bvert_map[vi] for vi in p.vertices])
bm_brow.normal_update()

brow_mesh = bpy.data.meshes.new("Eyebrow_Emitter_Mesh")
bm_brow.to_mesh(brow_mesh)
bm_brow.free()

brow_obj = bpy.data.objects.new("Athlete_Eyebrows_Emitter", brow_mesh)
bpy.context.collection.objects.link(brow_obj)
brow_obj.data.materials.append(mat_hair_bsdf)

arm_brow = brow_obj.modifiers.new(name="Armature", type="ARMATURE")
arm_brow.object = skel
for vg in hum.vertex_groups:
  b_vg = brow_obj.vertex_groups.new(name=vg.name)
  for old_vi, bm_v in bvert_map.items():
    try:
      w = vg.weight(old_vi)
      b_vg.add([bm_v.index], w, "REPLACE")
    except Exception:
      pass

ps_brow_mod = brow_obj.modifiers.new(name="BrowHair", type="PARTICLE_SYSTEM")
ps_brow = brow_obj.particle_systems["BrowHair"]
pset_b = ps_brow.settings
pset_b.type = "HAIR"
pset_b.count = 950
pset_b.hair_length = 0.0042  # 4.2 mm eyebrow strands
pset_b.child_type = "INTERPOLATED"
pset_b.rendered_child_count = 8  # 7,600 natural eyebrow hairs
pset_b.clump_factor = 0.20
pset_b.roughness_endpoint = 0.0010
pset_b.use_strand_primitive = True
pset_b.use_hair_bspline = True
pset_b.hair_step = 3
pset_b.material = 1
brow_obj.visible_camera = False

print("3D Eyebrows particle system successfully created!")

# ==============================================================================
# 6. SETUP STADIUM HDRI ENVIRONMENT & CHIAROSCURO LIGHTING
# ==============================================================================
print("--- 6. Setting up Stadium HDRI Environment ---")
world = scene.world
world.use_nodes = True
wn = world.node_tree.nodes
wn.clear()

w_out = wn.new("ShaderNodeOutputWorld")
w_mix = wn.new("ShaderNodeMixShader")
w_lightpath = wn.new("ShaderNodeLightPath")

# HDRI reflection background (for reflections in eyes, skin, sweat)
w_tex_hdri = wn.new("ShaderNodeTexEnvironment")
w_tex_hdri.image = bpy.data.images.load(
    "/Users/pavelnovosad/Desktop/Test/unity/Assets/Art/Sky/StadiumSky.hdr",
    check_existing=True,
)
w_bg_hdri = wn.new("ShaderNodeBackground")
w_bg_hdri.inputs["Strength"].default_value = 1.25
world.node_tree.links.new(
    w_tex_hdri.outputs["Color"], w_bg_hdri.inputs["Color"]
)

# Dark moody cinematic stadium atmosphere for camera view
w_bg_cam = wn.new("ShaderNodeBackground")
w_bg_cam.inputs["Color"].default_value = (0.012, 0.015, 0.022, 1.0)
w_bg_cam.inputs["Strength"].default_value = 0.50

# Mix: Camera ray -> w_bg_cam, Non-camera (reflections, GI) -> w_bg_hdri
world.node_tree.links.new(
    w_lightpath.outputs["Is Camera Ray"], w_mix.inputs["Factor"]
)
world.node_tree.links.new(w_bg_hdri.outputs["Background"], w_mix.inputs[1])
world.node_tree.links.new(w_bg_cam.outputs["Background"], w_mix.inputs[2])
world.node_tree.links.new(w_mix.outputs["Shader"], w_out.inputs["Surface"])

# Tune studio area lights for dramatic athletic chiaroscuro
bpy.data.objects["KeyLight_Octa"].data.energy = 950.0  # Crisp 45-deg key
bpy.data.objects["FillLight_Soft"].data.energy = 220.0  # Soft fill
bpy.data.objects["RimLeft_Strip"].data.energy = 380.0  # Crisp muscular rim
bpy.data.objects["RimRight_Strip"].data.energy = 350.0
bpy.data.objects["TopKicker"].data.energy = 240.0

# ==============================================================================
# 7. REFINE ATHLETIC POSE & CAMERAS
# ==============================================================================
print("--- 7. Refining Pose & Camera Framing ---")
# Adjust head/neck bone slightly upward so the athlete looks directly into the lens with confidence
skel.pose.bones["head"].rotation_quaternion = (0.998, 0.035, -0.010, -0.055)
skel.pose.bones["neck"].rotation_quaternion = (0.990, 0.065, 0.085, -0.065)

# Camera Portrait: eye-level telephoto framing
cam_port = bpy.data.objects["CamPortrait"]
cam_port.location = (0.0, -1.30, 1.63)
cam_port.rotation_euler = (math.radians(90), 0, 0)
cam_port.data.lens = 85.0
cam_port.data.dof.use_dof = True
cam_port.data.dof.focus_object = bpy.data.objects["FocusTarget_Face"]
cam_port.data.dof.aperture_fstop = 2.8

# Camera Main: full body athletic stance
cam_main = bpy.data.objects["CamMain"]
cam_main.location = (0.0, -3.10, 0.98)
cam_main.rotation_euler = (math.radians(88.5), 0, 0)
cam_main.data.lens = 65.0
cam_main.data.dof.use_dof = True
cam_main.data.dof.focus_object = bpy.data.objects["FocusTarget_Body"]
cam_main.data.dof.aperture_fstop = 5.0

# Cycles & Color Management
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - High Contrast"
scene.view_settings.exposure = -0.10
scene.cycles.use_denoising = True

bpy.ops.wm.save_mainfile()
print(
    "=== ALL UPGRADES APPLIED & dokonaly_atlet.blend SAVED SUCCESSFULLY! ==="
)
