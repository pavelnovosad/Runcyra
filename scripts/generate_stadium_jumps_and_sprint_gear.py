import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

def get_or_create_mat(name, color, metallic=0.0, roughness=0.4):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat

def create_stadium_jumps_and_sprint_gear():
    col_name = "Stadium_Track_And_Jump_Gear"
    if col_name not in bpy.data.collections:
        col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(col)
    else:
        col = bpy.data.collections[col_name]

    mat_carbon_pole = get_or_create_mat("MAT_Pole_Carbon", (0.12, 0.12, 0.14), metallic=0.3, roughness=0.2)
    mat_crossbar = get_or_create_mat("MAT_Crossbar_NeonYellow", (0.95, 0.85, 0.05), metallic=0.0, roughness=0.3)
    mat_hurdle_white = get_or_create_mat("MAT_Hurdle_White", (0.92, 0.92, 0.92), metallic=0.0, roughness=0.4)
    mat_steel = get_or_create_mat("MAT_Block_Steel", (0.70, 0.72, 0.75), metallic=0.9, roughness=0.3)
    mat_pad_red = get_or_create_mat("MAT_Block_PadRed", (0.80, 0.12, 0.10), metallic=0.0, roughness=0.8)

    created_objects = []

    # --------------------------------------------------------------------------
    # 1. SKOKANSKÁ TYČ (Délka 5.00 m, průměr 42 mm) + 8-KOSTNÍ RIG PRO OHYB V UNITY
    # --------------------------------------------------------------------------
    pole_arm_data = bpy.data.armatures.new("Armature_VaultingPole")
    pole_arm_obj = bpy.data.objects.new("VaultingPole_Rig", pole_arm_data)
    col.objects.link(pole_arm_obj)

    bpy.context.view_layer.objects.active = pole_arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    eb = pole_arm_data.edit_bones

    num_bones = 8
    pole_length = 5.00
    seg_len = pole_length / num_bones

    for i in range(num_bones):
        b = eb.new(f"PoleBone_{i}")
        b.head = Vector((0, 0, i * seg_len))
        b.tail = Vector((0, 0, (i + 1) * seg_len))
        if i > 0:
            b.parent = eb[f"PoleBone_{i-1}"]
            b.use_connect = True

    bpy.ops.object.mode_set(mode='OBJECT')

    # Mesh tyče s hustým dělením (64 prstenců) pro dokonale hladký ohyb
    pole_mesh = bpy.data.meshes.new("Mesh_VaultingPole_5m")
    pole_obj = bpy.data.objects.new("Prop_VaultingPole_5m", pole_mesh)
    col.objects.link(pole_obj)
    pole_obj.data.materials.append(mat_carbon_pole)

    bm = bmesh.new()
    rings = 64
    segs = 20
    radius = 0.021
    prev_ring = None

    for r in range(rings + 1):
        z = (r / rings) * pole_length
        curr_ring = [bm.verts.new((math.cos(s/segs*2*math.pi)*radius, math.sin(s/segs*2*math.pi)*radius, z)) for s in range(segs)]
        if prev_ring:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((prev_ring[s], prev_ring[sn], curr_ring[sn], curr_ring[s]))
        prev_ring = curr_ring

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(pole_mesh)
    bm.free()
    for p in pole_mesh.polygons: p.use_smooth = True

    # Navázání tyče na kostru s automatickými vahami
    bpy.ops.object.select_all(action='DESELECT')
    pole_obj.select_set(True)
    pole_arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = pole_arm_obj
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')

    created_objects.extend([pole_arm_obj, pole_obj])

    # --------------------------------------------------------------------------
    # 2. LAŤKA PRO SKOK O TYČI / VYSOKÝ (Délka 4.50 m, průměr 30 mm, trojhranné koncovky)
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
    # 3. PŘEKÁŽKA NA 110 M PŘEKÁŽEK MUŽI (Výška 1.067 m, šířka 1.20 m)
    # --------------------------------------------------------------------------
    hurdle_mesh = bpy.data.meshes.new("Mesh_Hurdle_1067mm")
    hurdle_obj = bpy.data.objects.new("Prop_Hurdle_1067mm", hurdle_mesh)
    col.objects.link(hurdle_obj)
    for m in [mat_steel, mat_hurdle_white]:
        hurdle_obj.data.materials.append(m)

    bm = bmesh.new()
    # Horní břevno překážky (šířka 1.20 m, výška 7 cm, v 1.067 m nad dráhou)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 1.032)) @ Matrix.Diagonal((1.20, 0.025, 0.07, 1.0)))
    for f in bm.faces: f.material_index = 1

    # Boční stojiny a spodní základny s protizávažím (0.70 m dopředu proti směru běhu)
    for sign_x in (-0.56, 0.56):
        # Svislá trubka
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sign_x, 0, 0.50)) @ Matrix.Diagonal((0.04, 0.04, 1.00, 1.0)))
        # Vodorovná noha se závažím
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sign_x, 0.32, 0.02)) @ Matrix.Diagonal((0.04, 0.70, 0.04, 1.0)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(hurdle_mesh)
    bm.free()
    for p in hurdle_mesh.polygons: p.use_smooth = True
    created_objects.append(hurdle_obj)

    # --------------------------------------------------------------------------
    # 4. STARTOVNÍ BLOKY (Středová kolejnice + 2 šikmé opěrky nohou)
    # --------------------------------------------------------------------------
    block_mesh = bpy.data.meshes.new("Mesh_StartingBlocks")
    block_obj = bpy.data.objects.new("Prop_StartingBlocks", block_mesh)
    col.objects.link(block_obj)
    for m in [mat_steel, mat_pad_red]:
        block_obj.data.materials.append(m)

    bm = bmesh.new()
    # Středová kolejnice (délka 80 cm)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.015)) @ Matrix.Diagonal((0.10, 0.80, 0.03, 1.0)))
    # Přední a zadní pedál
    for side_x, y_offset, tilt_deg in [(-0.12, -0.15, 42), (0.12, 0.18, 52)]:
        mat_pedal = Matrix.Translation((side_x, y_offset, 0.08)) @ Matrix.Rotation(math.radians(tilt_deg), 4, 'X') @ Matrix.Diagonal((0.12, 0.16, 0.025, 1.0))
        res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat_pedal)
        for v in res['verts']:
            for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(block_mesh)
    bm.free()
    for p in block_mesh.polygons: p.use_smooth = True
    created_objects.append(block_obj)

    print("Skokanská tyč s kostrou, laťka, překážka a startovní bloky jsou připraveny!")
    return created_objects

def export_gear(objects, output_dir):
    os.makedirs(output_dir, exist_ok=True)
    subfolder = os.path.join(output_dir, "TrackAndFieldEquipment")
    os.makedirs(subfolder, exist_ok=True)

    # 1. Export master combined file
    combined_path = os.path.join(output_dir, "Stadium_Track_And_Jump_Gear.fbx")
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
    print(f"Exported combined gear to: {combined_path}")

    # 2. Export individual items
    # Pole rig + mesh
    pole_rig = bpy.data.objects.get("VaultingPole_Rig")
    pole_mesh = bpy.data.objects.get("Prop_VaultingPole_5m")
    if pole_rig and pole_mesh:
        bpy.ops.object.select_all(action='DESELECT')
        pole_rig.select_set(True)
        pole_mesh.select_set(True)
        bpy.context.view_layer.objects.active = pole_rig
        path = os.path.join(subfolder, "Prop_VaultingPole_5m.fbx")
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

    for name in ["Prop_Crossbar_450cm", "Prop_Hurdle_1067mm", "Prop_StartingBlocks"]:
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

    objs = create_stadium_jumps_and_sprint_gear()

    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    models_dir = os.path.join(project_root, "unity", "Assets", "Resources", "Models")
    export_gear(objs, models_dir)
