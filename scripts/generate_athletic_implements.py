import bpy
import bmesh
import math
import os
from mathutils import Matrix

def create_mat(name, color, metallic=0.0, roughness=0.4):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Metallic"].default_value = metallic
        bsdf.inputs["Roughness"].default_value = roughness
    return mat

def create_world_athletics_implements():
    col_name = "Athletic_Implements"
    if col_name not in bpy.data.collections:
        col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(col)
    else:
        col = bpy.data.collections[col_name]

    mat_steel = create_mat("MAT_Steel_Polished", (0.82, 0.84, 0.88), metallic=0.95, roughness=0.18)
    mat_carbon = create_mat("MAT_Javelin_Carbon", (0.85, 0.12, 0.15), metallic=0.2, roughness=0.35)
    mat_cord = create_mat("MAT_Grip_Cord", (0.92, 0.92, 0.90), metallic=0.0, roughness=0.85)
    mat_discus_body = create_mat("MAT_Discus_Plate", (0.10, 0.35, 0.75), metallic=0.1, roughness=0.30)
    mat_iron_shot = create_mat("MAT_ShotPut_Iron", (0.25, 0.26, 0.28), metallic=0.85, roughness=0.45)
    mat_gold_baton = create_mat("MAT_Baton_Anodized", (0.95, 0.72, 0.12), metallic=0.90, roughness=0.25)

    # --------------------------------------------------------------------------
    # 1. MUŽSKÝ OŠTĚP (800 g, délka 2.65 m, těžiště v (0,0,0), špička míří do -Y / v Unity +Z)
    # --------------------------------------------------------------------------
    jav_mesh = bpy.data.meshes.new("Mesh_Javelin_800g")
    jav_obj = bpy.data.objects.new("Prop_Javelin_800g", jav_mesh)
    col.objects.link(jav_obj)
    for m in [mat_carbon, mat_steel, mat_cord]:
        jav_obj.data.materials.append(m)

    bm = bmesh.new()
    # Profil oštěpu podél osy -Y (v Unity při FBX exportu s -Z/Y je -Y přední osa +Z):
    # (vzdálenost_od_úchopu_v_metrech, poloměr_v_metrech, index_materiálu)
    javelin_sections = [
        ( 1.59, 0.002, 0), # Zadní špička (ocas oštěpu)
        ( 1.20, 0.009, 0),
        ( 0.60, 0.013, 0),
        ( 0.08, 0.015, 0), # Začátek provázkového úchopu (Grip)
        ( 0.08, 0.016, 2), # Provázkový úchop (16 cm dlouhý kolem těžiště 0.0)
        (-0.08, 0.016, 2),
        (-0.08, 0.015, 0), # Konec úchopu
        (-0.75, 0.012, 0), # Přední zúžení před kovovou hlavicí
        (-0.75, 0.012, 1), # Začátek ocelové špičky (délka špičky 31 cm)
        (-1.02, 0.004, 1),
        (-1.06, 0.0005, 1) # Ostrý hrot oštěpu (1.06 m před těžištěm)
    ]

    segs = 24
    prev_ring = None
    prev_mat = 0
    for y_pos, radius, mat_idx in javelin_sections:
        ring = []
        for s in range(segs):
            ang = (s / segs) * 2 * math.pi
            ring.append(bm.verts.new((math.cos(ang) * radius, y_pos, math.sin(ang) * radius)))
        if prev_ring:
            for s in range(segs):
                sn = (s + 1) % segs
                f = bm.faces.new((prev_ring[s], prev_ring[sn], ring[sn], ring[s]))
                f.material_index = prev_mat
        prev_ring = ring
        prev_mat = mat_idx

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(jav_mesh)
    bm.free()
    for p in jav_mesh.polygons: p.use_smooth = True

    # --------------------------------------------------------------------------
    # 2. ZÁVODNÍ DISK (2.0 kg, průměr 220 mm, tloušťka ve středu 44 mm, kovový lem 12 mm)
    # --------------------------------------------------------------------------
    disc_mesh = bpy.data.meshes.new("Mesh_Discus_2kg")
    disc_obj = bpy.data.objects.new("Prop_Discus_2kg", disc_mesh)
    col.objects.link(disc_obj)
    for m in [mat_discus_body, mat_steel]:
        disc_obj.data.materials.append(m)

    bm = bmesh.new()
    # Čočkovitý profil disku od středu (r=0) k okraji (r=0.110 m)
    disc_profile = [
        (0.000, 0.022, 0),
        (0.035, 0.021, 0),
        (0.075, 0.015, 0),
        (0.098, 0.008, 1), # Kovový obvodový ráfek (tvoří ~80 % hmotnosti disku)
        (0.110, 0.006, 1),
        (0.110, 0.000, 1)
    ]
    segs = 32
    for sign_z in (1.0, -1.0):
        prev_ring = None
        for r, h, mat_i in disc_profile:
            ring = [bm.verts.new((math.cos(s/segs*2*math.pi)*r, math.sin(s/segs*2*math.pi)*r, h*sign_z)) for s in range(segs)]
            if prev_ring:
                for s in range(segs):
                    sn = (s + 1) % segs
                    verts = (prev_ring[s], prev_ring[sn], ring[sn], ring[s]) if sign_z > 0 else (prev_ring[sn], prev_ring[s], ring[s], ring[sn])
                    f = bm.faces.new(verts)
                    f.material_index = mat_i
            prev_ring = ring

    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(disc_mesh)
    bm.free()
    for p in disc_mesh.polygons: p.use_smooth = True

    # --------------------------------------------------------------------------
    # 3. VRHACÍ KOULE (7.26 kg, průměr 120 mm / poloměr 0.060 m)
    # --------------------------------------------------------------------------
    shot_mesh = bpy.data.meshes.new("Mesh_ShotPut_7260g")
    shot_obj = bpy.data.objects.new("Prop_ShotPut_7260g", shot_mesh)
    col.objects.link(shot_obj)
    shot_obj.data.materials.append(mat_iron_shot)

    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=0.060)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(shot_mesh)
    bm.free()
    for p in shot_mesh.polygons: p.use_smooth = True

    # --------------------------------------------------------------------------
    # 4. ŠTAFETOVÝ KOLÍK (Délka 300 mm, průměr 38 mm)
    # --------------------------------------------------------------------------
    baton_mesh = bpy.data.meshes.new("Mesh_RelayBaton")
    baton_obj = bpy.data.objects.new("Prop_RelayBaton", baton_mesh)
    col.objects.link(baton_obj)
    baton_obj.data.materials.append(mat_gold_baton)

    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=False, cap_tris=False, segments=24,
        radius1=0.019, radius2=0.019, depth=0.30,
        matrix=Matrix.Rotation(math.radians(90), 4, 'X')
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(baton_mesh)
    bm.free()
    for p in baton_mesh.polygons: p.use_smooth = True

    print("Všechna atletická náčiní (Oštěp, Disk, Koule, Kolík) byla vygenerována v přesném měřítku 1:1!")
    return [jav_obj, disc_obj, shot_obj, baton_obj]

def export_implements(implements, output_dir):
    os.makedirs(output_dir, exist_ok=True)
    
    # 1. Export all together
    all_fbx = os.path.join(output_dir, "Athletic_Implements.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for obj in implements:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = implements[0]
    
    bpy.ops.export_scene.fbx(
        filepath=all_fbx,
        use_selection=True,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'MESH'},
        mesh_smooth_type='FACE'
    )
    print(f"Exported combined implements to: {all_fbx}")
    
    # 2. Export individual implements
    implements_subfolder = os.path.join(output_dir, "Implements")
    os.makedirs(implements_subfolder, exist_ok=True)
    for obj in implements:
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        filepath = os.path.join(implements_subfolder, f"{obj.name}.fbx")
        bpy.ops.export_scene.fbx(
            filepath=filepath,
            use_selection=True,
            apply_scale_options='FBX_SCALE_UNITS',
            axis_forward='-Z',
            axis_up='Y',
            use_space_transform=True,
            bake_space_transform=True,
            object_types={'MESH'},
            mesh_smooth_type='FACE'
        )
        print(f"Exported individual implement to: {filepath}")

if __name__ == "__main__":
    # Clear existing scene objects
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0

    implements = create_world_athletics_implements()

    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    models_dir = os.path.join(project_root, "unity", "Assets", "Resources", "Models")
    export_implements(implements, models_dir)
