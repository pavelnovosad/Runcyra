import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

def create_track_and_jump_equipment():
    scene = bpy.context.scene
    col_name = "World_Athletics_Track_And_Jump"
    if col_name in bpy.data.collections:
        col = bpy.data.collections[col_name]
    else:
        col = bpy.data.collections.new(col_name)
        scene.collection.children.link(col)

    def make_mat(name, color, rough=0.4, metal=0.0):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*color, 1.0)
            bsdf.inputs["Roughness"].default_value = rough
            bsdf.inputs["Metallic"].default_value = metal
        return m

    mat_carbon_pole = make_mat("MAT_CarbonPole", (0.08, 0.09, 0.11), rough=0.20, metal=0.1)
    mat_grip_tape   = make_mat("MAT_PoleTape", (0.85, 0.85, 0.88), rough=0.75, metal=0.0)
    mat_crossbar    = make_mat("MAT_Crossbar_Fiberglass", (0.95, 0.80, 0.10), rough=0.35)
    mat_board_white = make_mat("MAT_Board_White", (0.92, 0.92, 0.92), rough=0.60)
    mat_plasticine  = make_mat("MAT_Foul_PlasticineRed", (0.80, 0.12, 0.08), rough=0.55)
    mat_aluminium   = make_mat("MAT_StartingBlock_Alu", (0.75, 0.77, 0.80), rough=0.30, metal=0.85)
    mat_rubber_pad  = make_mat("MAT_Pedal_Rubber", (0.12, 0.35, 0.75), rough=0.75)

    created_objects = []

    # --------------------------------------------------------------------------
    # 1. SKOKANSKÁ TYČ (Délka 5.00 m, průměr 40 mm) + 8-KOSTNÍ ARMATURE PRO OHYB
    # --------------------------------------------------------------------------
    pole_len = 5.00
    num_bones = 8
    seg_len = pole_len / num_bones

    arm_data = bpy.data.armatures.new("Armature_PoleVault")
    pole_rig = bpy.data.objects.new("Prop_PoleVault_Rig", arm_data)
    col.objects.link(pole_rig)

    bpy.context.view_layer.objects.active = pole_rig
    bpy.ops.object.mode_set(mode='EDIT')
    eb = arm_data.edit_bones

    prev_bone = None
    for i in range(num_bones):
        b = eb.new(f"Pole_Bone_{i}")
        b.head = Vector((0, 0, i * seg_len))
        b.tail = Vector((0, 0, (i + 1) * seg_len))
        if prev_bone:
            b.parent = prev_bone
            b.use_connect = True
        prev_bone = b
    bpy.ops.object.mode_set(mode='OBJECT')

    pole_mesh = bpy.data.meshes.new("Mesh_PoleVault_5m")
    pole_obj = bpy.data.objects.new("Prop_PoleVault_5m", pole_mesh)
    col.objects.link(pole_obj)
    for m in [mat_carbon_pole, mat_grip_tape]:
        pole_obj.data.materials.append(m)

    bm = bmesh.new()
    rings = 64
    segs = 20
    radius = 0.020
    prev_ring = None
    for r_idx in range(rings + 1):
        z = (r_idx / rings) * pole_len
        ring = [bm.verts.new((math.cos(s/segs*2*math.pi)*radius, math.sin(s/segs*2*math.pi)*radius, z)) for s in range(segs)]
        if prev_ring:
            # Horní zóna úchopu (4.10 m až 4.75 m) dostane materiál omotávky
            mat_i = 1 if (4.10 <= z <= 4.75) else 0
            for s in range(segs):
                sn = (s + 1) % segs
                f = bm.faces.new((prev_ring[s], prev_ring[sn], ring[sn], ring[s]))
                f.material_index = mat_i
        prev_ring = ring

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(pole_mesh)
    bm.free()
    for p in pole_mesh.polygons: p.use_smooth = True

    # Plynulý výpočet vah kostí podél tyče pro dokonalý parabolický ohyb
    pole_obj.parent = pole_rig
    arm_mod = pole_obj.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod.object = pole_rig

    for i in range(num_bones):
        vg = pole_obj.vertex_groups.new(name=f"Pole_Bone_{i}")
        bone_center_z = (i + 0.5) * seg_len
        for v in pole_obj.data.vertices:
            dist = abs(v.co.z - bone_center_z)
            if dist < seg_len * 1.2:
                w = max(0.0, 1.0 - (dist / (seg_len * 1.2)))
                vg.add([v.index], w, 'REPLACE')

    created_objects.extend([pole_rig, pole_obj])

    # --------------------------------------------------------------------------
    # 2. SKOKANSKÁ LAŤKA (Délka 4.50 m pro tyč / 4.00 m pro výšku, průměr 30 mm)
    # --------------------------------------------------------------------------
    bar_mesh = bpy.data.meshes.new("Mesh_Crossbar_450cm")
    bar_obj = bpy.data.objects.new("Prop_Crossbar_450cm", bar_mesh)
    col.objects.link(bar_obj)
    bar_obj.data.materials.append(mat_crossbar)

    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=24,
        radius1=0.015, radius2=0.015, depth=4.50,
        matrix=Matrix.Rotation(math.radians(90), 4, 'Y')
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(bar_mesh)
    bm.free()
    for p in bar_mesh.polygons: p.use_smooth = True
    created_objects.append(bar_obj)

    # --------------------------------------------------------------------------
    # 3. ODRAZOVÉ PRKNO PRO DÁLKU / TROJSKOK (1.22 m šířka, 20 cm prkno + 10 cm plastelína)
    # --------------------------------------------------------------------------
    board_mesh = bpy.data.meshes.new("Mesh_TakeoffBoard")
    board_obj = bpy.data.objects.new("Prop_TakeoffBoard", board_mesh)
    col.objects.link(board_obj)
    for m in [mat_board_white, mat_plasticine]:
        board_obj.data.materials.append(m)

    bm = bmesh.new()
    # Bílé dřevěné prkno (Y: -0.20 až 0.00 m, kde Y = 0.00 je přesná odrazová čára!)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, -0.10, -0.01)) @ Matrix.Diagonal((1.22, 0.20, 0.02, 1.0)))
    for f in bm.faces: f.material_index = 0

    # Červená plastelínová indikační lišta přešlapu (Y: 0.00 až +0.10 m, zvýšená hrana 7 mm pod úhlem 45°)
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0.05, -0.006)) @ Matrix.Diagonal((1.22, 0.10, 0.027, 1.0)))
    for v in ret["verts"]:
        if v.co.y > 0.001 and v.co.z > 0.0:
            f_list = [f for f in v.link_faces]
            for f in f_list: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(board_mesh)
    bm.free()
    created_objects.append(board_obj)

    # --------------------------------------------------------------------------
    # 4. ATLETICKÁ PŘEKÁŽKA (Šířka 1.18 m, výška 1.067 m pro 110 m př. mužů, L-základna 0.70 m)
    # --------------------------------------------------------------------------
    hurdle_mesh = bpy.data.meshes.new("Mesh_TrackHurdle_1067mm")
    hurdle_obj = bpy.data.objects.new("Prop_TrackHurdle_1067mm", hurdle_mesh)
    col.objects.link(hurdle_obj)
    for m in [mat_aluminium, mat_board_white]:
        hurdle_obj.data.materials.append(m)

    bm = bmesh.new()
    for sign in (-1.0, 1.0):
        x_pos = 0.55 * sign
        # Vodorovná noha základny směřující PROTI běžci (-Y), aby se překážka překlápěla dopředu (+Y)
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x_pos, -0.35, 0.02)) @ Matrix.Diagonal((0.04, 0.70, 0.04, 1.0)))
        # Svislá stojina (výška 1.067 m)
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x_pos, 0.0, 0.5335)) @ Matrix.Diagonal((0.04, 0.04, 1.03, 1.0)))

    # Horní břevno překážky (šířka 1.18 m, výška 70 mm, tloušťka 20 mm)
    top_bar = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0.0, 1.032)) @ Matrix.Diagonal((1.18, 0.02, 0.07, 1.0)))
    for v in top_bar["verts"]:
        for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(hurdle_mesh)
    bm.free()
    created_objects.append(hurdle_obj)

    # --------------------------------------------------------------------------
    # 5. STARTOVNÍ BLOKY (Středová kolejnice + 2 šikmé opěrky chodidel)
    # --------------------------------------------------------------------------
    blocks_mesh = bpy.data.meshes.new("Mesh_StartingBlocks")
    blocks_obj = bpy.data.objects.new("Prop_StartingBlocks", blocks_mesh)
    col.objects.link(blocks_obj)
    for m in [mat_aluminium, mat_rubber_pad]:
        blocks_obj.data.materials.append(m)

    bm = bmesh.new()
    # Středová hliníková kolejnice (délka 85 cm)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, -0.45, 0.015)) @ Matrix.Diagonal((0.08, 0.85, 0.03, 1.0)))
    # Přední blok (pravá/levá noha, Y = -0.28 m, sklon 40°) a zadní blok (Y = -0.58 m, sklon 50°)
    for x_off, y_off, tilt_deg in [(-0.11, -0.28, 40), (0.11, -0.58, 50)]:
        rot = Matrix.Rotation(math.radians(tilt_deg), 4, 'X')
        pad = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x_off, y_off, 0.09)) @ rot @ Matrix.Diagonal((0.12, 0.18, 0.025, 1.0)))
        for v in pad["verts"]:
            for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(blocks_mesh)
    bm.free()
    created_objects.append(blocks_obj)

    print("Skokanská tyč s kostrou, laťka, prkno, překážka a startovní bloky byly vygenerovány!")
    return created_objects

def export_equipment(objects, output_dir):
    os.makedirs(output_dir, exist_ok=True)
    subfolder = os.path.join(output_dir, "TrackAndFieldEquipment")
    os.makedirs(subfolder, exist_ok=True)

    # 1. Export master combined file
    combined_path = os.path.join(output_dir, "World_Athletics_Track_And_Jump.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]

    bpy.ops.export_scene.fbx(
        filepath=combined_path,
        use_selection=True,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'ARMATURE', 'MESH'},
        mesh_smooth_type='FACE',
        add_leaf_bones=False
    )
    print(f"Exported combined equipment to: {combined_path}")

    # 2. Export individual items
    # Pole vault rig + mesh
    pole_rig = bpy.data.objects.get("Prop_PoleVault_Rig")
    pole_mesh = bpy.data.objects.get("Prop_PoleVault_5m")
    if pole_rig and pole_mesh:
        bpy.ops.object.select_all(action='DESELECT')
        pole_rig.select_set(True)
        pole_mesh.select_set(True)
        bpy.context.view_layer.objects.active = pole_rig
        path = os.path.join(subfolder, "Prop_PoleVault_5m.fbx")
        bpy.ops.export_scene.fbx(
            filepath=path,
            use_selection=True,
            apply_scale_options='FBX_SCALE_UNITS',
            axis_forward='-Z',
            axis_up='Y',
            use_space_transform=True,
            bake_space_transform=True,
            object_types={'ARMATURE', 'MESH'},
            mesh_smooth_type='FACE',
            add_leaf_bones=False
        )
        print(f"Exported: {path}")

    for name in ["Prop_Crossbar_450cm", "Prop_TakeoffBoard", "Prop_TrackHurdle_1067mm", "Prop_StartingBlocks"]:
        obj = bpy.data.objects.get(name)
        if obj:
            bpy.ops.object.select_all(action='DESELECT')
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            path = os.path.join(subfolder, f"{name}.fbx")
            bpy.ops.export_scene.fbx(
                filepath=path,
                use_selection=True,
                apply_scale_options='FBX_SCALE_UNITS',
                axis_forward='-Z',
                axis_up='Y',
                use_space_transform=True,
                bake_space_transform=True,
                object_types={'MESH'},
                mesh_smooth_type='FACE'
            )
            print(f"Exported: {path}")

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0

    objs = create_track_and_jump_equipment()

    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    models_dir = os.path.join(project_root, "unity", "Assets", "Resources", "Models")
    export_equipment(objs, models_dir)
