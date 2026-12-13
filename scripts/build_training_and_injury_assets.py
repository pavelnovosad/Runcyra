import bpy
import bmesh
import math
import os
import sys
from mathutils import Matrix

def make_mat(name, color, metallic=0.0, roughness=0.4):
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

def create_training_and_injury_assets():
    col = bpy.data.collections.get("Stadium_Pro_Equipment") or bpy.context.scene.collection

    mat_chrome = make_mat("MAT_Barbell_Chrome", (0.88, 0.90, 0.92), metallic=0.96, roughness=0.15)
    mat_iwf_red = make_mat("MAT_Plate_25kg_Red", (0.82, 0.08, 0.08), roughness=0.55)
    mat_iwf_blue = make_mat("MAT_Plate_20kg_Blue", (0.06, 0.25, 0.78), roughness=0.55)
    mat_ktape_pink = make_mat("MAT_KTape_Pink", (0.92, 0.12, 0.45), roughness=0.65)
    mat_wrap_black = make_mat("MAT_Hamstring_Neoprene", (0.08, 0.08, 0.10), roughness=0.70)
    mat_gold_trophy = make_mat("MAT_Trophy_Gold", (0.98, 0.78, 0.16), metallic=1.0, roughness=0.12)

    created_props = []
    created_injury_items = []

    # --------------------------------------------------------------------------
    # 1. OLYMPIJSKÁ VZPĚRAČSKÁ ČINKA (Osa 20 kg / 2.20 m + kotouče 25 kg a 20 kg -> 110 kg)
    # --------------------------------------------------------------------------
    bar_mesh = bpy.data.meshes.new("Mesh_Olympic_Barbell_110kg")
    bar_obj = bpy.data.objects.new("Training_Olympic_Barbell", bar_mesh)
    col.objects.link(bar_obj)
    for m in [mat_chrome, mat_iwf_red, mat_iwf_blue]:
        bar_obj.data.materials.append(m)

    bm = bmesh.new()
    # Ocelová osa (délka 2.20 m, průměr úchopu 28 mm)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.014, radius2=0.014, depth=2.20,
                          matrix=Matrix.Rotation(math.radians(90), 4, 'Y'))
    # Kotouče IWF (průměr 450 mm -> poloměr 0.225 m) na obou stranách
    for sign_x in (-1.0, 1.0):
        # Červený 25kg kotouč (vnitřní)
        res_r = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=0.225, radius2=0.225, depth=0.054,
                                      matrix=Matrix.Translation((0.68 * sign_x, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))
        for v in res_r['verts']:
            for f in v.link_faces: f.material_index = 1
        # Modrý 20kg kotouč (vnější)
        res_b = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=0.225, radius2=0.225, depth=0.048,
                                      matrix=Matrix.Translation((0.74 * sign_x, 0, 0)) @ Matrix.Rotation(math.radians(90), 4, 'Y'))
        for v in res_b['verts']:
            for f in v.link_faces: f.material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(bar_mesh)
    bm.free()
    created_props.append(bar_obj)

    # --------------------------------------------------------------------------
    # 2. ODPOROVÉ SPRINTERSKÉ SANĚ (Weighted Sprint Sled / Prowler)
    # --------------------------------------------------------------------------
    sled_mesh = bpy.data.meshes.new("Mesh_Sprint_WeightSled")
    sled_obj = bpy.data.objects.new("Training_Sprint_Sled", sled_mesh)
    col.objects.link(sled_obj)
    for m in [mat_wrap_black, mat_iwf_red]:
        sled_obj.data.materials.append(m)

    bm = bmesh.new()
    # Dvě lyžiny po stranách + středový trn na kotouče
    for sx in (-0.28, 0.28):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, 0, 0.02)) @ Matrix.Diagonal((0.06, 0.85, 0.04, 1.0)))
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.03)) @ Matrix.Diagonal((0.60, 0.10, 0.04, 1.0)))
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.024, radius2=0.024, depth=0.45,
                          matrix=Matrix.Translation((0, 0, 0.25)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(sled_mesh)
    bm.free()
    created_props.append(sled_obj)

    # --------------------------------------------------------------------------
    # 3. ZLATÁ OLYMPIJSKÁ TROFEJ (Victory Trophy Cup)
    # --------------------------------------------------------------------------
    trophy_mesh = bpy.data.meshes.new("Mesh_Victory_Trophy")
    trophy_obj = bpy.data.objects.new("Stadium_Victory_Trophy", trophy_mesh)
    col.objects.link(trophy_obj)
    trophy_obj.data.materials.append(mat_gold_trophy)

    bm = bmesh.new()
    # Podstavec
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.05)) @ Matrix.Diagonal((0.18, 0.18, 0.10, 1.0)))
    # Noha poháru
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.03, radius2=0.02, depth=0.15,
                          matrix=Matrix.Translation((0, 0, 0.175)))
    # Kalich poháru
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.12, radius2=0.04, depth=0.22,
                          matrix=Matrix.Translation((0, 0, 0.36)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(trophy_mesh)
    bm.free()
    created_props.append(trophy_obj)

    # --------------------------------------------------------------------------
    # 4. BANDÁŽ ZADNÍHO STEHNA (Hamstring Wrap) A KINEZIOLOGICKÝ TEJP RAMENE NA POSTAVĚ
    # --------------------------------------------------------------------------
    rig = bpy.data.objects.get("Athlete_Rig")
    body = bpy.data.objects.get("Body_Base")
    if rig and body:
        char_col = body.users_collection[0]

        # A) Neoprenová bandáž pravého stehna při nataženém hamstringu (Injury_Hamstring_Wrap_R)
        wrap = body.copy()
        wrap.data = body.data.copy()
        wrap.name = "Injury_Hamstring_Wrap_R"
        char_col.objects.link(wrap)

        bm = bmesh.new()
        bm.from_mesh(wrap.data)
        # Ponecháme prstenec na pravém stehně (X < -0.02, Z od 0.64 do 0.82)
        del_v = [v for v in bm.verts if not (0.64 <= v.co.z <= 0.82 and v.co.x < -0.02)]
        bmesh.ops.delete(bm, geom=del_v, context='VERTS')
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for v in bm.verts:
            v.co += v.normal * 0.0075
        bm.to_mesh(wrap.data)
        bm.free()
        wrap.data.materials.clear()
        wrap.data.materials.append(mat_wrap_black)
        wrap.parent = rig
        created_injury_items.append(wrap)

        # B) Kineziologický tejp na pravém oštěpařském rameni (Injury_Shoulder_KTape_R)
        ktape = body.copy()
        ktape.data = body.data.copy()
        ktape.name = "Injury_Shoulder_KTape_R"
        char_col.objects.link(ktape)

        bm = bmesh.new()
        bm.from_mesh(ktape.data)
        del_v2 = [v for v in bm.verts if not (1.42 <= v.co.z <= 1.55 and -0.32 <= v.co.x <= -0.14)]
        bmesh.ops.delete(bm, geom=del_v2, context='VERTS')
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for v in bm.verts:
            v.co += v.normal * 0.0035
        bm.to_mesh(ktape.data)
        bm.free()
        ktape.data.materials.clear()
        ktape.data.materials.append(mat_ktape_pink)
        ktape.parent = rig
        created_injury_items.append(ktape)

    print("Tréninková činka, sprinterské saně, trofej, bandáž hamstringu a kineziologický tejp byly vygenerovány!")
    return created_props, created_injury_items

def export_standalone_fbx(obj, filepath):
    os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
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
    print(f"Exported {obj.name} to {filepath}")

if __name__ == "__main__":
    script_dir = os.path.dirname(os.path.abspath(__file__))
    sys.path.append(script_dir)
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    models_dir = os.path.join(project_root, "unity", "Assets", "Resources", "Models")
    modular_athlete_dir = os.path.join(models_dir, "Modular_Athlete")

    from generate_modular_athlete import (
        setup_unity_scene, create_material_library, create_unity_humanoid_rig,
        add_athletic_prop_bones, create_athletic_body, create_all_modular_assets,
        bind_and_transfer_weights, export_for_unity, batch_export_modular_fbx
    )
    from add_skins_and_accessories import add_skins_and_accessories
    from build_stadium_pro_equipment_and_apparel import (
        create_procedural_athletic_shaders, add_pro_apparel_and_spiked_shoes
    )
    from add_facial_shapekeys_windsock_and_shotclock import add_facial_and_neck_shapekeys

    # 1. Setup Athlete base
    col = setup_unity_scene()
    base_mats = create_material_library()
    rig = create_unity_humanoid_rig(col)
    add_athletic_prop_bones()
    body = create_athletic_body(col, base_mats["Skin"])

    # 2. Add standard garments + accessories + pro items
    standard_garments = create_all_modular_assets(body, col, base_mats)
    accessories = add_skins_and_accessories()
    pro_mats = create_procedural_athletic_shaders()
    pro_items = add_pro_apparel_and_spiked_shoes(pro_mats)

    # 3. Create training equipment & injury models
    props, injury_items = create_training_and_injury_assets()

    # 4. Bind and weight transfer all garments, accessories, pro items & injury items
    all_garments_and_props = (standard_garments + accessories +
                              [i for i in pro_items if i.name != "Accessory_OlympicMedal"] +
                              injury_items)
    bind_and_transfer_weights(rig, body, all_garments_and_props)

    # 5. Add facial shape keys
    add_facial_and_neck_shapekeys()

    # 6. Export training props
    for prop in props:
        export_standalone_fbx(prop, os.path.join(models_dir, f"{prop.name}.fbx"))

    # 7. Export modular athlete and master FBX
    single_export = os.path.join(models_dir, "Modular_Athlete_Unity.fbx")
    export_for_unity(single_export)
    batch_export_modular_fbx(modular_athlete_dir)

    print("ALL TRAINING, INJURY AND ATHLETE ASSETS EXPORTED SUCCESSFULLY!")
