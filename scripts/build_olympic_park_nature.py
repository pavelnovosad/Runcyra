import bpy
import bmesh
import math
import random
import os
import uuid
from mathutils import Vector, Matrix, noise

def make_nature_mat(name, color, roughness=0.5, metallic=0.0, alpha=1.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if alpha < 1.0 and "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
    return mat

# ==============================================================================
# 1. DETAILNÍ REKURZIVNĚ VĚTVENÝ STROM S KORUNOU A VERTEX MASKOU PRO VÍTR
# ==============================================================================
def create_detailed_park_tree(col, name="Park_OakTree_Detailed"):
    mesh = bpy.data.meshes.new(f"Mesh_{name}")
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)

    mat_bark = make_nature_mat("MAT_Park_TreeBark", (0.24, 0.17, 0.11), roughness=0.88)
    mat_leaf = make_nature_mat("MAT_Park_FoliageGreen", (0.14, 0.38, 0.08), roughness=0.45)
    obj.data.materials.append(mat_bark)
    obj.data.materials.append(mat_leaf)

    bm = bmesh.new()
    random.seed(42)

    def grow_branch(start_pos, direction, length, r_base, r_tip, depth):
        end_pos = start_pos + direction * length
        segs = 10 if depth > 1 else 6
        rot = Vector((0, 0, 1)).rotation_difference(direction)

        ring_bottom = []
        ring_top = []
        for s in range(segs):
            ang = (s / segs) * 2 * math.pi
            p_b = start_pos + (rot @ Vector((math.cos(ang) * r_base, math.sin(ang) * r_base, 0)))
            p_t = end_pos + (rot @ Vector((math.cos(ang) * r_tip, math.sin(ang) * r_tip, 0)))
            ring_bottom.append(bm.verts.new(p_b))
            ring_top.append(bm.verts.new(p_t))

        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((ring_bottom[s], ring_bottom[sn], ring_top[sn], ring_top[s]))
            f.material_index = 0 # Kůra

        if depth > 0:
            # Rozvětvení na 3 dceřiné větve
            for i in range(3):
                yaw = (i / 3.0) * 2 * math.pi + random.uniform(-0.4, 0.4)
                tilt = random.uniform(0.38, 0.68)
                sub_dir = (direction * math.cos(tilt) + Vector((math.cos(yaw), math.sin(yaw), 0.25)) * math.sin(tilt)).normalized()
                grow_branch(end_pos, sub_dir, length * 0.72, r_tip, r_tip * 0.62, depth - 1)
        else:
            # Na koncích větviček vytvoříme bohaté trsy listů (Foliage Clusters)
            for _ in range(5):
                leaf_offset = Vector((random.uniform(-0.45, 0.45), random.uniform(-0.45, 0.45), random.uniform(-0.20, 0.40)))
                mat_l = Matrix.Translation(end_pos + leaf_offset) @ Matrix.Diagonal((0.55, 0.55, 0.38, 1.0))
                res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.65, matrix=mat_l)
                for v in res['verts']:
                    for f in v.link_faces:
                        f.material_index = 1 # Listí

    # Hlavní kmen rostoucí ze země (0,0,0) do výšky 6.5 m se 3 úrovněmi větvení
    grow_branch(Vector((0, 0, 0)), Vector((0, 0, 1)), length=2.4, r_base=0.36, r_tip=0.24, depth=3)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for p in mesh.polygons: p.use_smooth = True

    # Zápis Vertex Color masky pro ohýbání ve větru:
    # R = Ohýbání celého stromu podle výšky Z, G = Třepotání okrajových listů, B = Náhodná fáze větru
    vc = mesh.color_attributes.new(name="Tree_Wind_Mask", type='BYTE_COLOR', domain='CORNER')
    for poly in mesh.polygons:
        is_leaf = 1.0 if poly.material_index == 1 else 0.0
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            trunk_bend = min(1.0, max(0.0, v.z / 6.5))
            radial_flutter = min(1.0, math.sqrt(v.x*v.x + v.y*v.y) / 3.5) * is_leaf
            phase = (abs(math.sin(v.x * 12.3 + v.y * 7.7)))
            vc.data[loop_idx].color = (trunk_bend, radial_flutter, phase, 1.0)
    return obj

# ==============================================================================
# 2. TEKOUCÍ ŘEKA V PARKU S KAMENY A MASKOU PROUDU / PĚNY (Park_FlowingRiver)
# ==============================================================================
def create_flowing_river_and_rocks(col):
    mat_water = make_nature_mat("MAT_Park_FlowingWater", (0.04, 0.26, 0.34), roughness=0.06, metallic=0.1, alpha=0.82)
    mat_rock  = make_nature_mat("MAT_Park_RiverRock_Wet", (0.28, 0.30, 0.32), roughness=0.25)

    # A) Koryto vodní hladiny (délka 60 m, šířka 6 m, meandrující S-zatáčka)
    riv_mesh = bpy.data.meshes.new("Mesh_Park_RiverWater")
    riv_obj = bpy.data.objects.new("Park_FlowingRiver_Surface", riv_mesh)
    col.objects.link(riv_obj)
    riv_obj.data.materials.append(mat_water)

    bm = bmesh.new()
    length_steps = 60
    width_steps = 12
    river_len = 60.0
    river_width = 6.0

    grid = []
    for l in range(length_steps + 1):
        v_norm = l / length_steps
        y = (v_norm - 0.5) * river_len
        # Meandr (S-křivka koryta řeky v parku)
        center_x = math.sin(v_norm * math.pi * 2.0) * 4.5
        row = []
        for w in range(width_steps + 1):
            u_norm = w / width_steps
            x = center_x + (u_norm - 0.5) * river_width
            row.append(bm.verts.new((x, y, 0.0)))
        grid.append(row)

    for l in range(length_steps):
        for w in range(width_steps):
            bm.faces.new((grid[l][w], grid[l][w+1], grid[l+1][w+1], grid[l+1][w]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(riv_mesh)
    bm.free()

    # Vertex Color maska pro vodní shader v Unity:
    # R = Rychlost proudu (nejrychlejší uprostřed řeky), G = Bílá pěna u břehů
    vc_w = riv_mesh.color_attributes.new(name="Water_FlowFoam_Mask", type='BYTE_COLOR', domain='CORNER')
    for poly in riv_mesh.polygons:
        for loop_idx in poly.loop_indices:
            v_idx = riv_mesh.loops[loop_idx].vertex_index
            v = riv_mesh.vertices[v_idx].co
            center_x = math.sin(((v.y / river_len) + 0.5) * math.pi * 2.0) * 4.5
            dist_from_bank = 1.0 - min(1.0, abs(v.x - center_x) / (river_width * 0.5))
            foam_at_bank = 1.0 if dist_from_bank < 0.18 else 0.0
            vc_w.data[loop_idx].color = (dist_from_bank, foam_at_bank, 1.0, 1.0)

    # B) Mokré říční balvany vyčnívající z proudu
    rock_mesh = bpy.data.meshes.new("Mesh_Park_RiverBoulders")
    rock_obj = bpy.data.objects.new("Park_River_Boulders", rock_mesh)
    col.objects.link(rock_obj)
    rock_obj.data.materials.append(mat_rock)

    bm_r = bmesh.new()
    random.seed(101)
    for i in range(14):
        ry = (i / 14.0 - 0.5) * 50.0
        rx = math.sin(((ry / river_len) + 0.5) * math.pi * 2.0) * 4.5 + random.uniform(-2.2, 2.2)
        m_rock = Matrix.Translation((rx, ry, -0.05)) @ Matrix.Diagonal((random.uniform(0.4, 0.9), random.uniform(0.5, 1.1), random.uniform(0.25, 0.55), 1.0))
        bmesh.ops.create_icosphere(bm_r, subdivisions=2, radius=0.6, matrix=m_rock)

    # Organické zvlnění a fasetování říčních balvanů
    for v in bm_r.verts:
        p = v.co
        n_val = noise.noise(Vector((p.x * 2.4, p.y * 2.4, p.z * 2.4)))
        trig_val = math.sin(p.x * 5.2 + p.y * 3.7) * math.cos(p.z * 6.1) * 0.06
        v.co += v.normal * (n_val * 0.14 + trig_val)

    bmesh.ops.recalc_face_normals(bm_r, faces=bm_r.faces)
    bm_r.to_mesh(rock_mesh)
    bm_r.free()
    for p in rock_mesh.polygons:
        p.use_smooth = True

    vc_r = rock_mesh.color_attributes.new(name="Realism_PBR_Mask", type='BYTE_COLOR', domain='CORNER')
    for poly in rock_mesh.polygons:
        ny = max(0.0, poly.normal.z)
        for loop_idx in poly.loop_indices:
            v = rock_mesh.vertices[rock_mesh.loops[loop_idx].vertex_index].co
            ao = min(1.0, max(0.25, (v.z + 0.35) / 0.85))
            moss = min(1.0, max(0.0, ny * 0.85 if v.z > 0.06 else 0.0))
            wetness = min(1.0, max(0.15, 1.0 - max(0.0, v.z) * 2.4))
            var = 0.5 + 0.5 * math.sin(v.x * 6.1 + v.y * 9.3)
            vc_r.data[loop_idx].color = (ao, moss, wetness, var)

    return riv_obj, rock_obj

# ==============================================================================
# 3. MODELY ZVÍŘAT V PARKU S SHAPE KEYS PRO ANIMACI (Pták, Labuť/Kachna, Veverka, Ryba)
# ==============================================================================
def create_park_wildlife_models(col):
    mat_bird = make_nature_mat("MAT_Animal_Bird", (0.18, 0.22, 0.28), roughness=0.5)
    mat_swan = make_nature_mat("MAT_Animal_SwanWhite", (0.95, 0.95, 0.93), roughness=0.4)
    mat_squirrel = make_nature_mat("MAT_Animal_SquirrelRed", (0.62, 0.26, 0.10), roughness=0.7)
    mat_fish = make_nature_mat("MAT_Animal_KoiFishOrange", (0.95, 0.38, 0.06), roughness=0.15)

    # 1. PTÁK S MÁVAJÍCÍMI KŘÍDLY (Animal_ParkBird + ShapeKeys 'Wing_Flap', 'Tail_Pitch')
    b_mesh = bpy.data.meshes.new("Mesh_Animal_Bird")
    b_obj = bpy.data.objects.new("Animal_ParkBird_Prefab", b_mesh)
    col.objects.link(b_obj)
    b_obj.data.materials.append(mat_bird)

    bm = bmesh.new()
    # Anatomický trup, krk a hlava
    bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=0.058, matrix=Matrix.Diagonal((0.75, 1.75, 0.68, 1.0)))
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.036, matrix=Matrix.Translation((0.0, 0.095, 0.042)) @ Matrix.Diagonal((0.9, 1.1, 0.95, 1.0)))
    # Špičatý zobák směrem dopředu (+Y)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.012, radius2=0.001, depth=0.045,
                          matrix=Matrix.Translation((0.0, 0.145, 0.040)) @ Matrix.Rotation(math.radians(-90), 4, 'X'))
    # Vějíř ocasních per (-Y)
    for ang_deg in (-16, 0, 16):
        m_tail = Matrix.Translation((0.0, -0.145, 0.012)) @ Matrix.Rotation(math.radians(ang_deg), 4, 'Z') @ Matrix.Rotation(math.radians(12), 4, 'X') @ Matrix.Diagonal((0.032, 0.11, 0.008, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m_tail)
    # Segmentovaná levá a pravá křídla (vnitřní předloktí + vnější letky)
    for sign_x in (-1.0, 1.0):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sign_x * 0.10, 0.01, 0.014)) @ Matrix.Diagonal((0.14, 0.105, 0.012, 1.0)))
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sign_x * 0.21, -0.005, 0.010)) @ Matrix.Diagonal((0.11, 0.078, 0.008, 1.0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(b_mesh)
    bm.free()
    for p in b_mesh.polygons:
        p.use_smooth = True

    b_obj.shape_key_add(name="Basis", from_mix=False)
    sk_flap = b_obj.shape_key_add(name="Wing_Flap", from_mix=False)
    for i, vb in enumerate(b_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        if abs(co.x) > 0.045:
            co.z += (abs(co.x) - 0.045) * 0.90  # Zdvih křídel při mávnutí
        sk_flap.data[i].co = co
    sk_tail = b_obj.shape_key_add(name="Tail_Pitch", from_mix=False)
    for i, vb in enumerate(b_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        if co.y < -0.09:
            co.z += (-0.09 - co.y) * 0.45
        sk_tail.data[i].co = co

    # 2. LABUŤ / VODNÍ PTÁK NA ŘECE (Animal_Waterfowl_Swan + ShapeKey 'Neck_Grace')
    s_mesh = bpy.data.meshes.new("Mesh_Animal_Swan")
    s_obj = bpy.data.objects.new("Animal_Waterfowl_Swan_Prefab", s_mesh)
    col.objects.link(s_obj)
    s_obj.data.materials.append(mat_swan)

    bm = bmesh.new()
    # Plovoucí trup + zvednutá složená křídla
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.22, matrix=Matrix.Diagonal((0.82, 1.45, 0.62, 1.0)))
    for sign_x in (-1.0, 1.0):
        bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.14,
                                  matrix=Matrix.Translation((sign_x * 0.09, 0.04, 0.08)) @ Matrix.Diagonal((0.45, 1.45, 0.68, 1.0)))
    # Vícesegmentový esovitý krk (5 článků) + hlava + zobák
    neck_pts = [
        (0.0, -0.20, 0.08, 0.052),
        (0.0, -0.26, 0.20, 0.040),
        (0.0, -0.22, 0.34, 0.032),
        (0.0, -0.26, 0.45, 0.028),
        (0.0, -0.32, 0.50, 0.042),
    ]
    for nx, ny, nz, nr in neck_pts:
        bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=nr, matrix=Matrix.Translation((nx, ny, nz)))
    bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.024, radius2=0.006, depth=0.075,
                          matrix=Matrix.Translation((0.0, -0.39, 0.49)) @ Matrix.Rotation(math.radians(-90), 4, 'X'))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(s_mesh)
    bm.free()
    for p in s_mesh.polygons:
        p.use_smooth = True

    s_obj.shape_key_add(name="Basis", from_mix=False)
    sk_swan_neck = s_obj.shape_key_add(name="Neck_Grace", from_mix=False)
    for i, vb in enumerate(s_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        if co.y < -0.18 and co.z > 0.12:
            co.y -= (co.z - 0.12) * 0.18
            co.z += 0.025
        sk_swan_neck.data[i].co = co

    # 3. VEVERKA V TRÁVĚ PARKU (Animal_ParkSquirrel + ShapeKeys 'Hop_Stretch', 'Tail_Twitch')
    sq_mesh = bpy.data.meshes.new("Mesh_Animal_Squirrel")
    sq_obj = bpy.data.objects.new("Animal_ParkSquirrel_Prefab", sq_mesh)
    col.objects.link(sq_obj)
    sq_obj.data.materials.append(mat_squirrel)

    bm = bmesh.new()
    # Trup, hlava, špičatá ouška, 4 tlapky a vícesegmentový klenutý huňatý ocas
    bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=10, radius=0.085, matrix=Matrix.Translation((0, 0.01, 0.085)) @ Matrix.Diagonal((0.72, 1.32, 0.78, 1.0)))
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.052, matrix=Matrix.Translation((0, 0.115, 0.155)) @ Matrix.Diagonal((0.85, 1.05, 0.85, 1.0)))
    for sign_x in (-1.0, 1.0):
        bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.012, radius2=0.002, depth=0.032,
                              matrix=Matrix.Translation((sign_x * 0.024, 0.11, 0.205)))
        # Přední a zadní tlapky
        bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.014, radius2=0.010, depth=0.065,
                              matrix=Matrix.Translation((sign_x * 0.038, 0.075, 0.035)))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.022, radius2=0.012, depth=0.075,
                              matrix=Matrix.Translation((sign_x * 0.044, -0.055, 0.040)))
    for tx, ty, tz, tr in [
        (0.0, -0.10, 0.12, 0.042),
        (0.0, -0.15, 0.20, 0.058),
        (0.0, -0.13, 0.29, 0.064),
        (0.0, -0.07, 0.34, 0.048),
    ]:
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=tr, matrix=Matrix.Translation((tx, ty, tz)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(sq_mesh)
    bm.free()
    for p in sq_mesh.polygons:
        p.use_smooth = True

    sq_obj.shape_key_add(name="Basis", from_mix=False)
    sk_hop = sq_obj.shape_key_add(name="Hop_Stretch", from_mix=False)
    for i, vb in enumerate(sq_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        if co.y > 0.04:
            co.y += 0.035
            co.z += 0.025
        sk_hop.data[i].co = co
    sk_sq_tail = sq_obj.shape_key_add(name="Tail_Twitch", from_mix=False)
    for i, vb in enumerate(sq_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        if co.z > 0.16 and co.y < -0.05:
            co.y += 0.030
            co.z += 0.020
        sk_sq_tail.data[i].co = co

    # 4. KOI KAPŘI / RYBY POD HLADINOU ŘEKY (Animal_RiverKoiFish + ShapeKey 'Swim_Wave')
    f_mesh = bpy.data.meshes.new("Mesh_Animal_KoiFish")
    f_obj = bpy.data.objects.new("Animal_RiverFish_Prefab", f_mesh)
    col.objects.link(f_obj)
    f_obj.data.materials.append(mat_fish)

    bm = bmesh.new()
    # Vřetenovité tělo koi kapra + hřbetní ploutev + prsní ploutve + rozdvojená ocasní ploutev
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.115, matrix=Matrix.Diagonal((0.36, 1.85, 0.52, 1.0)))
    # Hřbetní ploutev
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0.0, -0.02, 0.072)) @ Matrix.Diagonal((0.008, 0.14, 0.055, 1.0)))
    # Párové prsní ploutve
    for sign_x in (-1.0, 1.0):
        bmesh.ops.create_cube(bm, size=1.0,
                              matrix=Matrix.Translation((sign_x * 0.052, 0.05, -0.018)) @ Matrix.Rotation(math.radians(sign_x * 28), 4, 'Z') @ Matrix.Diagonal((0.075, 0.045, 0.006, 1.0)))
    # Rozdvojená ocasní ploutev (-Y)
    for sign_z in (-1.0, 1.0):
        bmesh.ops.create_cube(bm, size=1.0,
                              matrix=Matrix.Translation((0.0, -0.225, sign_z * 0.024)) @ Matrix.Rotation(math.radians(sign_z * 22), 4, 'X') @ Matrix.Diagonal((0.010, 0.085, 0.048, 1.0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(f_mesh)
    bm.free()
    for p in f_mesh.polygons:
        p.use_smooth = True

    f_obj.shape_key_add(name="Basis", from_mix=False)
    sk_swim = f_obj.shape_key_add(name="Swim_Wave", from_mix=False)
    for i, vb in enumerate(f_mesh.shape_keys.key_blocks["Basis"].data):
        co = vb.co.copy()
        co.x += math.sin(co.y * 12.0) * 0.032 * max(0.0, (0.15 - co.y) / 0.40)
        sk_swim.data[i].co = co

    return b_obj, s_obj, sq_obj, f_obj

def ensure_meta(filepath):
    meta_path = filepath + ".meta"
    if not os.path.exists(meta_path):
        guid = uuid.uuid4().hex
        meta_content = f"""fileFormatVersion: 2
guid: {guid}
ModelImporter:
  serializedVersion: 22200
  internalIDToNameTable: []
  externalObjects: {{}}
  materials:
    materialImportMode: 1
    materialName: 0
    materialSearch: 1
  animationType: 2
  bakeSimulation: 0
"""
        with open(meta_path, "w") as f:
            f.write(meta_content)
        print(f"Created meta: {meta_path}")

def export_fbx(obj_list, filepath):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obj_list:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj_list[0]

    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=filepath,
        use_selection=True,
        apply_unit_scale=True,
        bake_space_transform=True,
        object_types={'MESH', 'ARMATURE'},
        add_leaf_bones=False,
        mesh_smooth_type='FACE'
    )
    ensure_meta(filepath)
    print(f"Exported: {filepath}")

def build_all_olympic_park():
    # Smažeme staré objekty s těmito názvy
    target_names = [
        "Park_OakTree_Detailed", "Park_FlowingRiver_Surface", "Park_River_Boulders",
        "Animal_ParkBird_Prefab", "Animal_Waterfowl_Swan_Prefab",
        "Animal_ParkSquirrel_Prefab", "Animal_RiverFish_Prefab"
    ]
    for name in target_names:
        old_obj = bpy.data.objects.get(name)
        if old_obj:
            bpy.data.objects.remove(old_obj, do_unlink=True)

    col_name = "Olympic_Park_Nature"
    col = bpy.data.collections.get(col_name)
    if not col:
        col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(col)

    tree_obj = create_detailed_park_tree(col)
    riv_obj, rock_obj = create_flowing_river_and_rocks(col)
    b_obj, s_obj, sq_obj, f_obj = create_park_wildlife_models(col)

    all_objs = [tree_obj, riv_obj, rock_obj, b_obj, s_obj, sq_obj, f_obj]

    models_dir = "/Users/pavelnovosad/Desktop/Test/unity/Assets/Resources/Models"

    # Export master collection FBX
    export_fbx(all_objs, os.path.join(models_dir, "Olympic_Park_Nature.fbx"))

    # Export individual modular FBXs
    export_fbx([tree_obj], os.path.join(models_dir, "Park_OakTree_Detailed.fbx"))
    export_fbx([riv_obj], os.path.join(models_dir, "Park_FlowingRiver_Surface.fbx"))
    export_fbx([rock_obj], os.path.join(models_dir, "Park_River_Boulders.fbx"))
    export_fbx([b_obj], os.path.join(models_dir, "Animal_ParkBird_Prefab.fbx"))
    export_fbx([s_obj], os.path.join(models_dir, "Animal_Waterfowl_Swan_Prefab.fbx"))
    export_fbx([sq_obj], os.path.join(models_dir, "Animal_ParkSquirrel_Prefab.fbx"))
    export_fbx([f_obj], os.path.join(models_dir, "Animal_RiverFish_Prefab.fbx"))

    print("Olympijský park (detailní stromy, tekoucí řeka s kameny a 4 druhy zvířat) byl úspěšně vygenerován a vyexportován do Unity!")

if __name__ == "__main__":
    build_all_olympic_park()
