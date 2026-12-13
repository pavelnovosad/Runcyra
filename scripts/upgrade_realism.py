import math
import random
import bmesh
import bpy
from mathutils import Vector

# Reload the freshly generated 4096x4096 face texture
img_face = bpy.data.images.get('Athlete_Face_Details')
if img_face:
  img_face.reload()
  print('Reloaded Athlete_Face_Details:', img_face.size[:])

print('=== 2. UPGRADING SKIN SHADER (MBLab_skin3 & MBLab_Skin3) ===')
mat_skin = bpy.data.materials['MBLab_skin3']
nt_top = mat_skin.node_tree

# Tune top-level MBLab_skin3 value inputs for realistic athletic skin without blotchy artifacts
nt_top.nodes['skin_veins'].outputs[0].default_value = 0.04
nt_top.nodes['skin_melanin'].outputs[0].default_value = 0.14
nt_top.nodes['skin_blush'].outputs[0].default_value = 0.28
nt_top.nodes['skin_oil'].outputs[0].default_value = 0.44
nt_top.nodes['skin_bump'].outputs[0].default_value = 0.18

# Enhance Hair3DBump so crisp individual eyebrow hairs and buzzcut follicles have realistic 3D relief
if 'Hair3DBump' in nt_top.nodes:
  hb = nt_top.nodes['Hair3DBump']
  hb.inputs['Strength'].default_value = 0.24
  hb.inputs['Distance'].default_value = 0.0015

# Inside Skin_Color (NodeGroup.008): eliminate blotchy Subtract/Screen artifacts
ng_color = bpy.data.node_groups['NodeGroup.008']
# Mix.003 is SCREEN of Melanin Map; set Factor to 0.0
if 'Mix.003' in ng_color.nodes:
  ng_color.nodes['Mix.003'].inputs[0].default_value = 0.0
# Mix.002 was SUBTRACT of procedural noise creating blotchy patches; change to SOFT_LIGHT with subtle factor 0.15
if 'Mix.002' in ng_color.nodes:
  ng_color.nodes['Mix.002'].blend_type = 'SOFT_LIGHT'
  ng_color.nodes['Mix.002'].inputs[0].default_value = 0.15

# Inside Skin_SSS (NodeGroup.011): fix the 5 cm wax blur!
ng_sss = bpy.data.node_groups['NodeGroup.011']
sss_skin = ng_sss.nodes['Subsurface Scattering.001']
sss_flesh = ng_sss.nodes['Subsurface Scattering.004']

sss_skin.falloff = 'RANDOM_WALK_SKIN'
sss_skin.inputs['Scale'].default_value = 0.0035  # 3.5 mm epidermis scatter
sss_skin.inputs['Radius'].default_value = (1.0, 0.35, 0.20)
sss_skin.inputs['Anisotropy'].default_value = 0.80

sss_flesh.falloff = 'RANDOM_WALK_SKIN'
sss_flesh.inputs['Scale'].default_value = (
    0.0090  # 9 mm deep dermis scatter (was 50 mm!)
)
sss_flesh.inputs['Radius'].default_value = (1.0, 0.32, 0.16)
sss_flesh.inputs['Anisotropy'].default_value = 0.80

# Inside MBLab_Skin3:
# 1) Mix natural rosy-terracotta lip coloration using Lip Map into Skin_Color output before Skin_SSS
# 2) Connect Bump (pores + lip creases) into Bump.002 so skin pores and lip creases render in 3D!
# 3) Connect Group.008 / Group.007 (roughness variation from Sebum + Pointiness) into Skin_Shine & Sebum_Shine Roughness!
ng_main = bpy.data.node_groups['MBLab_Skin3']

# Add Lip_Tint_Mix node inside MBLab_Skin3 if not present
lip_mix = ng_main.nodes.get('Lip_Tint_Mix')
if lip_mix is None:
  lip_mix = ng_main.nodes.new('ShaderNodeMix')
  lip_mix.name = 'Lip_Tint_Mix'
  lip_mix.data_type = 'RGBA'
  lip_mix.blend_type = 'MIX'
  lip_mix.clamp_factor = True

# Scale Lip Map by 0.55 so lips have a natural masculine rosy-terracotta vermilion tone
lip_fac = ng_main.nodes.get('Lip_Tint_Factor')
if lip_fac is None:
  lip_fac = ng_main.nodes.new('ShaderNodeMath')
  lip_fac.name = 'Lip_Tint_Factor'
lip_fac.operation = 'MULTIPLY'
lip_fac.inputs[1].default_value = 0.52

ng_in = ng_main.nodes['Group Input']
skin_col_node = ng_main.nodes['Skin_Color']
skin_sss_node = ng_main.nodes['Skin_SSS']

ng_main.links.new(ng_in.outputs['Lip Map'], lip_fac.inputs[0])
ng_main.links.new(lip_fac.outputs['Value'], lip_mix.inputs[0])
ng_main.links.new(skin_col_node.outputs['skin'], lip_mix.inputs[6])
# Rich masculine lip vermilion color in linear RGB
lip_mix.inputs[7].default_value = (0.24, 0.052, 0.042, 1.0)
ng_main.links.new(lip_mix.outputs[2], skin_sss_node.inputs['skin'])
ng_main.links.new(
    lip_mix.outputs[2], ng_main.nodes['Mix.001'].inputs[6]
)  # Also update EEVEE Principled BSDF

# Connect procedural pores + lip wrinkles into Bump, and chain Hair_Normal -> Bump -> Bump.002 -> Skin_SSS & Shine!
bump_pores = ng_main.nodes['Bump']
bump_main = ng_main.nodes['Bump.002']
bump_pores.inputs['Strength'].default_value = 0.28
bump_pores.inputs['Distance'].default_value = 0.0025

# Combine Math.017 (pores) and Math.004 (lip vertical creases) into Bump.Height
lip_pore_add = ng_main.nodes.get('Lip_Pore_Add')
if lip_pore_add is None:
  lip_pore_add = ng_main.nodes.new('ShaderNodeMath')
  lip_pore_add.name = 'Lip_Pore_Add'
lip_pore_add.operation = 'ADD'
ng_main.links.new(ng_main.nodes['Math.017'].outputs['Value'], lip_pore_add.inputs[0])
ng_main.links.new(ng_main.nodes['Math.004'].outputs['Value'], lip_pore_add.inputs[1])
ng_main.links.new(lip_pore_add.outputs['Value'], bump_pores.inputs['Height'])

# Chain Hair_Normal into bump_pores.Normal, then bump_pores.Normal into bump_main.Normal
ng_main.links.new(ng_in.outputs['Hair_Normal'], bump_pores.inputs['Normal'])
ng_main.links.new(bump_pores.outputs['Normal'], bump_main.inputs['Normal'])
bump_main.inputs['Strength'].default_value = 0.55
bump_main.inputs['Distance'].default_value = 0.0035

# Also feed bump_main.Normal into Skin_SSS Subsurface Scattering nodes so SSS respects pore normals!
if 'Normal' not in [i.name for i in ng_sss.interface.items_tree if getattr(i, 'in_out', '') == 'INPUT']:
  ng_sss.interface.new_socket(name='Normal', in_out='INPUT', socket_type='NodeSocketVector')
sss_in = ng_sss.nodes['Group Input']
ng_sss.links.new(sss_in.outputs['Normal'], sss_skin.inputs['Normal'])
ng_sss.links.new(sss_in.outputs['Normal'], sss_flesh.inputs['Normal'])
ng_main.links.new(bump_main.outputs['Normal'], skin_sss_node.inputs['Normal'])

# Connect spatially varying roughness (Group.008) into Sebum_Shine Roughness, and tune Skin_Shine
sebum_shine = ng_main.nodes['Sebum_Shine']
skin_shine = ng_main.nodes['Skin_Shine']
ng_main.links.new(ng_main.nodes['Group.008'].outputs['Value'], sebum_shine.inputs['Roughness'])
ng_main.links.new(bump_main.outputs['Normal'], sebum_shine.inputs['Fresnel Normal'])
ng_main.links.new(bump_main.outputs['Normal'], skin_shine.inputs['Fresnel Normal'])
skin_shine.inputs['Roughness'].default_value = 0.38
skin_shine.inputs['Amount'].default_value = 0.45

# Also fix Principled BSDF inside MBLab_Skin3 in case EEVEE/bake is ever used
pbsdf = ng_main.nodes['Principled BSDF']
pbsdf.subsurface_method = 'RANDOM_WALK_SKIN'
pbsdf.inputs['Subsurface Weight'].default_value = 0.65
pbsdf.inputs['Subsurface Scale'].default_value = 0.005

print('=== 3. ENHANCING EYE & IRIS REALISM ===')
mat_eyes = bpy.data.materials['MBlab_human_eyes']
mat_eyes.node_tree.nodes['Group.001'].inputs['SubSurface'].default_value = (
    0.004,
    0.002,
    0.001,
    1.0,
)
mat_eyes.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.02

mat_iris = bpy.data.materials['MBLab_Iris_V4']
mat_iris.node_tree.nodes['eyes_value'].outputs[0].default_value = 1.35
mat_iris.node_tree.nodes['eyes_saturation'].outputs[0].default_value = 1.15

print('=== 4. REMOVING WAIST HOLES, ADDING SUBSURF TO HUMAN & LEVELING SHORTS ===')
hum = bpy.data.objects['MBLab_human_male']
# Remove Mask_Shorts modifier so zero black triangle holes can ever appear at the waistband
for mod in list(hum.modifiers):
  if mod.type == 'MASK' or 'Mask' in mod.name:
    mname = mod.name
    hum.modifiers.remove(mod)
    print('Removed modifier from human:', mname)

# Ensure Subdivision Surface modifier is on MBLab_human_male for ultra-smooth silhouette
sub_hum = hum.modifiers.get('Subdivision')
if sub_hum is None:
  sub_hum = hum.modifiers.new(name='Subdivision', type='SUBSURF')
sub_hum.levels = 1
sub_hum.render_levels = 2
sub_hum.uv_smooth = 'PRESERVE_BOUNDARIES'

# Smooth and level the boundary rings of Athletic_Shorts so waist and leg hems are razor-clean
sh = bpy.data.objects['Athletic_Shorts']
bm_sh = bmesh.new()
bm_sh.from_mesh(sh.data)
for _ in range(4):
  b_verts = [v for v in bm_sh.verts if v.is_boundary]
  new_co = {}
  for v in b_verts:
    nb = [e.other_vert(v) for e in v.link_edges if e.is_boundary]
    if len(nb) == 2:
      avg = (nb[0].co + nb[1].co) * 0.5
      z_t = 1.032 if v.co.z > 0.9 else 0.722
      new_co[v] = (v.co.x * 0.5 + avg.x * 0.5, v.co.y * 0.5 + avg.y * 0.5, z_t)
  for v, co in new_co.items():
    v.co.x, v.co.y, v.co.z = co
bm_sh.normal_update()
bm_sh.to_mesh(sh.data)
bm_sh.free()
sh.data.update()

# Ensure Displace modifier on Athletic_Shorts gives 5.5 mm clearance over subdivided body
if 'Displace' in sh.modifiers:
  sh.modifiers['Displace'].mid_level = 0.0
  sh.modifiers['Displace'].strength = 0.0055

print('=== 5. REFINING NATURAL ATHLETIC ARM & HAND POSE ===')
arm = bpy.data.objects['MBLab_skeleton_muscle_fk']
arm.pose.bones['upperarm_L'].rotation_quaternion = (0.905, -0.04, -0.05, -0.420)
arm.pose.bones['upperarm_R'].rotation_quaternion = (0.935, -0.02, 0.04, 0.350)
arm.pose.bones['lowerarm_L'].rotation_quaternion = (0.985, 0.130, -0.09, -0.07)
arm.pose.bones['lowerarm_R'].rotation_quaternion = (0.988, 0.120, 0.06, 0.06)
arm.pose.bones['hand_L'].rotation_euler = (0.02, 0.06, -0.08)
arm.pose.bones['hand_R'].rotation_euler = (0.02, -0.05, 0.08)

# Slightly natural graduated curl across fingers (index least curled, pinky most curled)
finger_curls = {'index': 0.14, 'middle': 0.18, 'ring': 0.22, 'pinky': 0.26}
for fname, curl in finger_curls.items():
  for side in ['L', 'R']:
    for seg in ['01', '02', '03']:
      bname = f'{fname}{seg}_{side}'
      if bname in arm.pose.bones:
        arm.pose.bones[bname].rotation_euler = (curl, 0.0, 0.0)

bpy.context.view_layer.update()

print('=== 6. REGENERATING SWEAT DROPLETS ON POSED SUBDIVIDED MESH ===')
#Temporarily set human Subdivision levels=1 for fast evaluation and accurate surface placement
depsgraph = bpy.context.evaluated_depsgraph_get()
hum_eval = hum.evaluated_get(depsgraph)
mesh_eval = hum_eval.to_mesh()

sweat_obj = bpy.data.objects.get('Sweat_Droplets')
if sweat_obj is not None:
  bm_sw = bmesh.new()
  rng_sw = random.Random(777)
  candidates = []
  for p in mesh_eval.polygons:
    if p.material_index == 6:
      c = p.center
      n = p.normal
      # Upper chest, clavicles, deltoids, forehead/temples, and upper abs
      if (1.18 <= c.z <= 1.48 and c.y < -0.02 and n.y < -0.25) or (
          1.73 <= c.z <= 1.77 and abs(c.x) < 0.065 and c.y < -0.12
      ):
        candidates.append((Vector(c), Vector(n)))

  rng_sw.shuffle(candidates)
  for center, normal in candidates[:95]:
    r = rng_sw.uniform(0.0010, 0.0022)
    res = bmesh.ops.create_icosphere(bm_sw, subdivisions=2, radius=r)
    pos = center + normal * (r * 0.55)
    for v in res['verts']:
      # Slightly elongate droplet vertically along gravity
      v.co.z *= 1.25
      v.co += pos
  for f in bm_sw.faces:
    f.smooth = True
  bm_sw.to_mesh(sweat_obj.data)
  bm_sw.free()
  sweat_obj.data.update()
  # Disable shadows cast by microscopic glass droplets so Cycles doesn't waste time on refractive shadow rays
  sweat_obj.visible_shadow = False

hum_eval.to_mesh_clear()

print('=== 7. OPTIMIZING CYCLES & COLOR MANAGEMENT FOR PHOTOREALISM ===')
scene = bpy.context.scene
scene.view_settings.view_transform = 'AgX'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.view_settings.exposure = 0.15

scene.cycles.max_bounces = 8
scene.cycles.diffuse_bounces = 4
scene.cycles.glossy_bounces = 4
scene.cycles.transmission_bounces = 4
scene.cycles.volume_bounces = 0
scene.cycles.transparent_max_bounces = 8
scene.cycles.caustics_reflective = False
scene.cycles.caustics_refractive = False

bpy.ops.wm.save_mainfile()
print('Successfully saved upgraded dokonaly_atlet.blend!')
