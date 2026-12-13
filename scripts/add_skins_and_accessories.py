import bpy
import bmesh
import math
import os
from mathutils import Matrix

def create_mat_simple(name, color, metallic=0.0, roughness=0.4):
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

def add_skins_and_accessories():
    rig = bpy.data.objects.get("Athlete_Rig")
    body = bpy.data.objects.get("Body_Base")
    if not rig or not body:
        print("Nejprve spusť základní skript atleta!")
        return []

    col = body.users_collection[0]

    mat_bib = create_mat_simple("MAT_Bib_Paper", (0.96, 0.96, 0.96), roughness=0.75)
    mat_visor = create_mat_simple("MAT_Sunglasses_Iridium", (0.95, 0.25, 0.05), metallic=0.95, roughness=0.08)
    mat_headband = create_mat_simple("MAT_Headband_White", (0.92, 0.92, 0.95), roughness=0.65)
    mat_ktape = create_mat_simple("MAT_KinesioTape_Cyan", (0.05, 0.65, 0.88), roughness=0.55)

    created_accessories = []

    # 1. STARTOVNÍ ČÍSLO NA HRUDI (Bib_Number_Front) - připojené ke kosti Chest
    bib_mesh = bpy.data.meshes.new("Mesh_Bib_Number_Front")
    bib_obj = bpy.data.objects.new("Accessory_Bib_Front", bib_mesh)
    col.objects.link(bib_obj)
    bib_obj.data.materials.append(mat_bib)

    bm = bmesh.new()
    # Mírně prohnutý obdélník 22 x 16 cm na přední straně hrudníku
    cols_grid, rows_grid = 8, 4
    w, h = 0.22, 0.16
    verts_grid = []
    for r in range(rows_grid + 1):
        row_verts = []
        z = 1.30 + (r / rows_grid) * h
        for c in range(cols_grid + 1):
            x = -w * 0.5 + (c / cols_grid) * w
            # Prohnutí podle hrudníku (Y ~ -0.145)
            y = -0.146 + (x * x) * 0.85
            row_verts.append(bm.verts.new((x, y, z)))
        verts_grid.append(row_verts)

    for r in range(rows_grid):
        for c in range(cols_grid):
            bm.faces.new((verts_grid[r][c], verts_grid[r][c+1], verts_grid[r+1][c+1], verts_grid[r+1][c]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(bib_mesh)
    bm.free()

    # Navázání na kost Chest
    bib_obj.parent = rig
    vg_chest = bib_obj.vertex_groups.new(name="Chest")
    vg_chest.add(range(len(bib_mesh.vertices)), 1.0, 'REPLACE')
    arm_mod = bib_obj.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod.object = rig
    created_accessories.append(bib_obj)

    # 2. AERODYNAMICKÉ SPRINTERSKÉ BRÝLE (Accessory_Sunglasses_Aero) - připojené k Head
    glasses_mesh = bpy.data.meshes.new("Mesh_Sunglasses_Aero")
    glasses_obj = bpy.data.objects.new("Accessory_Sunglasses_Aero", glasses_mesh)
    col.objects.link(glasses_obj)
    glasses_obj.data.materials.append(mat_visor)

    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=False, cap_tris=False, segments=24,
        radius1=0.098, radius2=0.098, depth=0.038,
        matrix=Matrix.Translation((0, -0.02, 1.755))
    )
    # Odstranění zadní poloviny prstence (zůstane jen přední sportovní štít přes oči)
    del_verts = [v for v in bm.verts if v.co.y > 0.01]
    bmesh.ops.delete(bm, geom=del_verts, context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(glasses_mesh)
    bm.free()

    glasses_obj.parent = rig
    vg_head = glasses_obj.vertex_groups.new(name="Head")
    vg_head.add(range(len(glasses_mesh.vertices)), 1.0, 'REPLACE')
    arm_mod2 = glasses_obj.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod2.object = rig
    created_accessories.append(glasses_obj)

    # 3. SPORTOVNÍ ČELENKA (Accessory_Headband)
    hb_mesh = bpy.data.meshes.new("Mesh_Headband")
    hb_obj = bpy.data.objects.new("Accessory_Headband", hb_mesh)
    col.objects.link(hb_obj)
    hb_obj.data.materials.append(mat_headband)

    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm, cap_ends=False, cap_tris=False, segments=28,
        radius1=0.099, radius2=0.097, depth=0.032,
        matrix=Matrix.Translation((0, -0.01, 1.795))
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(hb_mesh)
    bm.free()

    hb_obj.parent = rig
    vg_hb = hb_obj.vertex_groups.new(name="Head")
    vg_hb.add(range(len(hb_mesh.vertices)), 1.0, 'REPLACE')
    arm_mod3 = hb_obj.modifiers.new(name="Armature", type='ARMATURE')
    arm_mod3.object = rig
    created_accessories.append(hb_obj)

    print("Startovní číslo (Bib), sprinterské brýle a čelenka byly úspěšně vytvořeny!")
    return created_accessories

if __name__ == "__main__":
    # If run standalone, load modular athlete pipeline and add accessories
    import sys
    script_dir = os.path.dirname(os.path.abspath(__file__))
    sys.path.append(script_dir)
    from generate_modular_athlete import build_complete_athlete

    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    single_export = os.path.join(project_root, "unity", "Assets", "Resources", "Models", "Modular_Athlete_Unity.fbx")
    batch_folder = os.path.join(project_root, "unity", "Assets", "Resources", "Models", "Modular_Athlete")

    # Build athlete, add accessories, and re-export
    from generate_modular_athlete import (
        setup_unity_scene, create_material_library, create_unity_humanoid_rig,
        add_athletic_prop_bones, create_athletic_body, create_all_modular_assets,
        bind_and_transfer_weights, export_for_unity, batch_export_modular_fbx
    )

    col = setup_unity_scene()
    mats = create_material_library()
    rig = create_unity_humanoid_rig(col)
    add_athletic_prop_bones()
    body = create_athletic_body(col, mats["Skin"])
    garments = create_all_modular_assets(body, col, mats)
    accessories = add_skins_and_accessories()
    bind_and_transfer_weights(rig, body, garments + accessories)

    export_for_unity(single_export)
    batch_export_modular_fbx(batch_folder)
