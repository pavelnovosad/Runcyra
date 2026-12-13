import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

def add_facial_and_neck_shapekeys():
    body = bpy.data.objects.get("Body_Base")
    if not body or body.type != 'MESH':
        print("Body_Base object not found!")
        return

    bpy.context.view_layer.objects.active = body
    if not body.data.shape_keys:
        body.shape_key_add(name="Basis", from_mix=False)

    mesh = body.data
    basis = mesh.shape_keys.key_blocks["Basis"].data

    def get_key(name):
        sk = mesh.shape_keys.key_blocks.get(name) or body.shape_key_add(name=name, from_mix=False)
        sk.value = 0.0
        return sk

    # 1. FACE_ROAR_EFFORT (Výkřik při odhodu oštěpu/koule + napnuté krční šlachy a trapézy)
    sk_roar = get_key("Face_RoarEffort")
    for i, vb in enumerate(basis):
        co = vb.co.copy()
        # Otevření spodní čelisti (Z: 1.63 až 1.69, přední část obličeje Y < -0.05)
        if 1.63 <= co.z <= 1.69 and co.y < -0.05:
            co.z -= 0.022 * ((1.69 - co.z) / 0.06)
            co.y += 0.006
        # Vystouplé krční svaly (sternocleidomastoideus) a trapézy při maximálním úsilí (Z: 1.52 až 1.63)
        elif 1.52 <= co.z <= 1.63:
            co.x *= 1.09
            co.y *= 1.06
        sk_roar.data[i].co = co

    # 2. FACE_FOCUS_SQUINT (Soustředěný pohled v blocích / před rozběhem)
    sk_focus = get_key("Face_FocusSquint")
    for i, vb in enumerate(basis):
        co = vb.co.copy()
        # Pokles obočí a přimhouření očí (Z: 1.74 až 1.78, Y < -0.06)
        if 1.74 <= co.z <= 1.78 and co.y < -0.06:
            co.z -= 0.007
            co.y -= 0.003
        sk_focus.data[i].co = co

    # 3. FACE_PANTING (Pootevřená ústa při těžkém vydýchávání po 400 m / 1500 m)
    sk_pant = get_key("Face_ExhaustedPanting")
    for i, vb in enumerate(basis):
        co = vb.co.copy()
        if 1.63 <= co.z <= 1.68 and co.y < -0.06:
            co.z -= 0.011
        sk_pant.data[i].co = co

    print("Obličejové a krční Shape Keys (Výkřik, Soustředění, Zadýchání) byly vytvořeny!")

def create_windsock_and_shotclock():
    col = bpy.data.collections.get("Stadium_Pro_Equipment") or bpy.context.scene.collection

    # 1. VĚTRNÝ RUKÁV (Stadium Windsock) pro vizuální indikaci směru a síly větru u oštěpu/dálky
    ws_mesh = bpy.data.meshes.new("Mesh_Stadium_Windsock")
    ws_obj = bpy.data.objects.new("Stadium_Windsock_Indicator", ws_mesh)
    col.objects.link(ws_obj)

    bm = bmesh.new()
    # Stožár (výška 3.5 m)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.025, radius2=0.02, depth=3.50,
                          matrix=Matrix.Translation((0, 0, 1.75)))
    # Kužel látkového rukávu (délka 1.20 m, 5 červeno-bílých pruhů)
    bmesh.ops.create_cone(bm, cap_ends=False, segments=20, radius1=0.18, radius2=0.07, depth=1.20,
                          matrix=Matrix.Translation((0, -0.65, 3.40)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ws_mesh)
    bm.free()

    # Přidání materiálů
    mat_metal = bpy.data.materials.get("SKIN_Steel_Spikes") or bpy.data.materials.new("SKIN_Steel_Spikes")
    mat_cloth = bpy.data.materials.get("SKIN_Electronic_Red") or bpy.data.materials.new("SKIN_Electronic_Red")
    ws_obj.data.materials.append(mat_metal)
    ws_obj.data.materials.append(mat_cloth)

    # 2. DIGITÁLNÍ ODPOČET 60 SEKUND NA POKUS (Field Event Shot Clock)
    clk_mesh = bpy.data.meshes.new("Mesh_Field_ShotClock")
    clk_obj = bpy.data.objects.new("Stadium_Field_ShotClock_60s", clk_mesh)
    col.objects.link(clk_obj)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.55)) @ Matrix.Diagonal((0.90, 0.25, 1.10, 1.0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(clk_mesh)
    bm.free()
    clk_obj.data.materials.append(mat_cloth)

    print("Stadium Windsock a 60s Shot Clock byly vytvořeny!")
    return ws_obj, clk_obj

def export_standalone_prop(obj, filepath):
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

    # 1. Setup Athlete base
    col = setup_unity_scene()
    base_mats = create_material_library()
    rig = create_unity_humanoid_rig(col)
    add_athletic_prop_bones()
    body = create_athletic_body(col, base_mats["Skin"])

    # 2. Add standard modular garments + accessories + pro apparel
    standard_garments = create_all_modular_assets(body, col, base_mats)
    accessories = add_skins_and_accessories()
    pro_mats = create_procedural_athletic_shaders()
    pro_items = add_pro_apparel_and_spiked_shoes(pro_mats)

    all_garments_and_props = standard_garments + accessories + [i for i in pro_items if i.name != "Accessory_OlympicMedal"]
    bind_and_transfer_weights(rig, body, all_garments_and_props)

    # 3. Add facial and neck shape keys to Body_Base
    add_facial_and_neck_shapekeys()

    # 4. Create Windsock and Shot Clock
    ws_obj, clk_obj = create_windsock_and_shotclock()

    # 5. Export individual props
    export_standalone_prop(ws_obj, os.path.join(models_dir, "Stadium_Windsock_Indicator.fbx"))
    export_standalone_prop(clk_obj, os.path.join(models_dir, "Stadium_Field_ShotClock_60s.fbx"))

    # 6. Re-export Athlete models with the new facial shapekeys
    single_export = os.path.join(models_dir, "Modular_Athlete_Unity.fbx")
    export_for_unity(single_export)
    batch_export_modular_fbx(modular_athlete_dir)

    print("ALL FACIAL SHAPEKEYS AND STADIUM PROPS GENERATED AND EXPORTED SUCCESSFULLY!")
