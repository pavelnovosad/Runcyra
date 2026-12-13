import bpy
import bmesh
import math
import os
import sys
from mathutils import Vector, Matrix

# ==============================================================================
# 1. PROCEDURÁLNÍ PBR SHADERY (Karbonová vazba, Aero síťovina dresu, Tartan, Zlato)
# ==============================================================================
def create_procedural_athletic_shaders():
    mats = {}

    def make_base_mat(name, color, metallic=0.0, roughness=0.4):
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

    # 1. Karbonové vlákno (pro oštěpy, tyče a podrážky treter)
    mat_carbon = make_base_mat("SKIN_Carbon_Weave", (0.06, 0.06, 0.07), metallic=0.35, roughness=0.22)
    nodes = mat_carbon.node_tree.nodes
    links = mat_carbon.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    checker = nodes.new(type="ShaderNodeTexChecker")
    checker.inputs["Scale"].default_value = 180.0
    checker.inputs["Color1"].default_value = (0.04, 0.04, 0.05, 1.0)
    checker.inputs["Color2"].default_value = (0.14, 0.14, 0.16, 1.0)
    bump = nodes.new(type="ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.15
    links.new(checker.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(checker.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    mats["Carbon"] = mat_carbon

    # 2. Prodyšná Aero síťovina dresu (Hexagonal Mesh Fabric)
    mat_aero = make_base_mat("SKIN_Aero_SpeedSuit_Blue", (0.04, 0.22, 0.68), metallic=0.05, roughness=0.48)
    nodes_a = mat_aero.node_tree.nodes
    links_a = mat_aero.node_tree.links
    bsdf_a = nodes_a.get("Principled BSDF")
    voronoi = nodes_a.new(type="ShaderNodeTexVoronoi")
    voronoi.inputs["Scale"].default_value = 240.0
    bump_a = nodes_a.new(type="ShaderNodeBump")
    bump_a.inputs["Strength"].default_value = 0.20
    links_a.new(voronoi.outputs["Distance"], bump_a.inputs["Height"])
    links_a.new(bump_a.outputs["Normal"], bsdf_a.inputs["Normal"])
    mats["AeroSuit"] = mat_aero

    # 3. Ostatní prémiové povrchy a skiny
    mats["Gold_Olympic"] = make_base_mat("SKIN_Olympic_Gold", (0.98, 0.76, 0.18), metallic=1.0, roughness=0.14)
    mats["Steel_Spikes"] = make_base_mat("SKIN_Steel_Spikes", (0.85, 0.87, 0.90), metallic=0.98, roughness=0.12)
    mats["Omega_Red"]    = make_base_mat("SKIN_Electronic_Red", (0.82, 0.08, 0.08), metallic=0.2, roughness=0.35)
    mats["Mat_FoamBlue"] = make_base_mat("SKIN_LandingMat_Blue", (0.06, 0.28, 0.65), metallic=0.0, roughness=0.75)
    mats["Board_White"]  = make_base_mat("SKIN_TakeoffBoard_Wood", (0.94, 0.94, 0.92), metallic=0.0, roughness=0.55)
    mats["Plasticine"]   = make_base_mat("SKIN_Foul_PlasticineRed", (0.85, 0.15, 0.10), metallic=0.0, roughness=0.85)
    mats["Sleeve_Neon"]  = make_base_mat("SKIN_Compression_Neon", (0.85, 0.98, 0.08), metallic=0.0, roughness=0.40)

    return mats

def assign_materials(obj, mat_list):
    for m in mat_list:
        obj.data.materials.append(m)

# ==============================================================================
# 2. KOMPLETNÍ STADIONOVÉ VYBAVENÍ (Kladivo, Elektronické bloky, Prkno, Šuplík, Duchna, Podium)
# ==============================================================================
def build_complete_stadium_equipment(mats):
    col_name = "Stadium_Pro_Equipment"
    if col_name not in bpy.data.collections:
        col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(col)
    else:
        col = bpy.data.collections[col_name]

    created_objects = []

    # --------------------------------------------------------------------------
    # A) ATLETICKÉ KLADIVO (7.26 kg, celková délka 1.215 m: koule + drát + madlo)
    # --------------------------------------------------------------------------
    ham_mesh = bpy.data.meshes.new("Mesh_Hammer_7260g")
    ham_obj = bpy.data.objects.new("Prop_Hammer_7260g", ham_mesh)
    col.objects.link(ham_obj)
    assign_materials(ham_obj, [mats["Gold_Olympic"], mats["Steel_Spikes"], mats["Omega_Red"]])

    bm = bmesh.new()
    # 1. Trojúhelníkové madlo (Grip) v počátku (0,0,0), aby sedělo do ruky Prop_Hand.R
    bmesh.ops.create_cone(bm, cap_ends=True, segments=3, radius1=0.055, radius2=0.055, depth=0.012,
                          matrix=Matrix.Translation((0, -0.04, 0)))
    for f in bm.faces: f.material_index = 2
    # 2. Ocelový drát (průměr 3 mm, délka 1.02 m)
    res_wire = bmesh.ops.create_cone(bm, cap_ends=False, segments=12, radius1=0.0018, radius2=0.0018, depth=1.02,
                                     matrix=Matrix.Translation((0, -0.55, 0)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    for v in res_wire['verts']:
        for f in v.link_faces: f.material_index = 1
    # 3. Koule kladiva na konci drátu (poloměr 0.060 m)
    res_ball = bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=16, radius=0.060,
                                         matrix=Matrix.Translation((0, -1.12, 0)))
    for v in res_ball['verts']:
        for f in v.link_faces: f.material_index = 0

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ham_mesh)
    bm.free()
    for p in ham_mesh.polygons: p.use_smooth = True
    created_objects.append(ham_obj)

    # --------------------------------------------------------------------------
    # B) ELEKTRONICKÉ STARTOVNÍ BLOKY SE SENZORY, REPRODUKTOREM A ČÍSLEM DRÁHY
    # --------------------------------------------------------------------------
    blk_mesh = bpy.data.meshes.new("Mesh_Pro_Electronic_Blocks")
    blk_obj = bpy.data.objects.new("Stadium_Electronic_StartingBlocks", blk_mesh)
    col.objects.link(blk_obj)
    assign_materials(blk_obj, [mats["Steel_Spikes"], mats["Omega_Red"], mats["Carbon"]])

    bm = bmesh.new()
    # Středová duralová kolejnice se zářezy (délka 95 cm)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.02)) @ Matrix.Diagonal((0.11, 0.95, 0.04, 1.0)))
    # Zadní akustický reproduktor výstřelu + tlakový senzor ulítlého startu
    res_spk = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0.44, 0.07)) @ Matrix.Diagonal((0.16, 0.12, 0.09, 1.0)))
    for v in res_spk['verts']:
        for f in v.link_faces: f.material_index = 1
    # Přední a zadní ergonomický pedál s karbonovou základnou
    for side_x, y_pos, angle in [(-0.13, -0.18, 40), (0.13, 0.14, 50)]:
        m_pad = Matrix.Translation((side_x, y_pos, 0.09)) @ Matrix.Rotation(math.radians(angle), 4, 'X') @ Matrix.Diagonal((0.14, 0.19, 0.03, 1.0))
        res_p = bmesh.ops.create_cube(bm, size=1.0, matrix=m_pad)
        for v in res_p['verts']:
            for f in v.link_faces: f.material_index = 2
    # Boční elektronický jehlan s číslem dráhy (Lane Box)
    res_lane = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.18, radius2=0.08, depth=0.28,
                                     matrix=Matrix.Translation((-0.45, -0.35, 0.14)))
    for v in res_lane['verts']:
        for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(blk_mesh)
    bm.free()
    created_objects.append(blk_obj)

    # --------------------------------------------------------------------------
    # C) ODRAZOVÉ PRKNO NA SKOK DALEKÝ + ČERVENÁ PLASTELÍNA (1.22 m x 0.30 m)
    # --------------------------------------------------------------------------
    brd_mesh = bpy.data.meshes.new("Mesh_LongJump_TakeoffBoard")
    brd_obj = bpy.data.objects.new("Stadium_LongJump_Board", brd_mesh)
    col.objects.link(brd_obj)
    assign_materials(brd_obj, [mats["Board_White"], mats["Plasticine"]])

    bm = bmesh.new()
    # Bílé dřevěné odrazové břevno (šířka 1.22 m, délka 20 cm)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0.10, 0.005)) @ Matrix.Diagonal((1.22, 0.20, 0.02, 1.0)))
    # Červený plastelínový indikátor přešlapu (šířka 1.22 m, délka 10 cm, vyvýšený o 7 mm se zkosením)
    res_pl = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, -0.05, 0.009)) @ Matrix.Diagonal((1.22, 0.10, 0.025, 1.0)))
    for v in res_pl['verts']:
        for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(brd_mesh)
    bm.free()
    created_objects.append(brd_obj)

    # --------------------------------------------------------------------------
    # D) ŠUPLÍK PRO SKOK O TYČI (Pole Vault Plant Box - délka 1.00 m, šířka 60 -> 15 cm)
    # --------------------------------------------------------------------------
    box_mesh = bpy.data.meshes.new("Mesh_PoleVault_PlantBox")
    box_obj = bpy.data.objects.new("Stadium_PoleVault_PlantBox", box_mesh)
    col.objects.link(box_obj)
    box_obj.data.materials.append(mats["Steel_Spikes"])

    bm = bmesh.new()
    # Lichoběžníkové koryto klesající do hloubky -0.20 m u dorazové stěny
    v1 = bm.verts.new((-0.30,  1.00,  0.00))
    v2 = bm.verts.new(( 0.30,  1.00,  0.00))
    v3 = bm.verts.new(( 0.075, 0.00, -0.20))
    v4 = bm.verts.new((-0.075, 0.00, -0.20))
    v5 = bm.verts.new((-0.075, 0.00,  0.00))
    v6 = bm.verts.new(( 0.075, 0.00,  0.00))
    bm.faces.new((v1, v2, v3, v4)) # Šikmé dno šuplíku
    bm.faces.new((v4, v3, v6, v5)) # Zadní dorazová stěna pro špičku tyče
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(box_mesh)
    bm.free()
    created_objects.append(box_obj)

    # --------------------------------------------------------------------------
    # E) DOSKOČIŠTĚ (DUCHNA 6 x 6 x 0.8 m) + STOJANY PRO SKOK O TYČI A VYSOKÝ
    # --------------------------------------------------------------------------
    mat_mesh = bpy.data.meshes.new("Mesh_Jump_LandingMat_And_Standards")
    mat_obj = bpy.data.objects.new("Stadium_Jump_LandingMat", mat_mesh)
    col.objects.link(mat_obj)
    assign_materials(mat_obj, [mats["Mat_FoamBlue"], mats["Steel_Spikes"]])

    bm = bmesh.new()
    # Hlavní dopadová matrace (6.0 m šířka x 5.0 m délka x 0.80 m výška)
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, -2.60, 0.40)) @ Matrix.Diagonal((6.00, 5.00, 0.80, 1.0)))
    # Dva vysoké hliníkové stojany po stranách (výška 6.30 m pro skok o tyči)
    for sx in (-2.30, 2.30):
        res_st = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, 0.0, 3.15)) @ Matrix.Diagonal((0.08, 0.08, 6.30, 1.0)))
        for v in res_st['verts']:
            for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mat_mesh)
    bm.free()
    created_objects.append(mat_obj)

    # --------------------------------------------------------------------------
    # F) STUPNĚ VÍTĚZŮ (Medailové Podium 1 - 2 - 3)
    # --------------------------------------------------------------------------
    pod_mesh = bpy.data.meshes.new("Mesh_Victory_Podium")
    pod_obj = bpy.data.objects.new("Stadium_Victory_Podium", pod_mesh)
    col.objects.link(pod_obj)
    assign_materials(pod_obj, [mats["Board_White"], mats["Gold_Olympic"]])

    bm = bmesh.new()
    # 1. místo (střed, výška 55 cm), 2. místo (vlevo, 40 cm), 3. místo (vpravo, 28 cm)
    for x_pos, height in [(0.0, 0.55), (-0.95, 0.40), (0.95, 0.28)]:
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x_pos, 0, height*0.5)) @ Matrix.Diagonal((0.92, 0.80, height, 1.0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(pod_mesh)
    bm.free()
    created_objects.append(pod_obj)

    print(f"Vytvořeno {len(created_objects)} prvků profesionálního stadionového vybavení!")
    return created_objects

# ==============================================================================
# 3. NOVÉ OBLEČENÍ NA ATLETA: TRETRY S OCELOVÝMI HŘEBY, KOMBINÉZA, NÁVLEKY, MEDAILE
# ==============================================================================
def add_pro_apparel_and_spiked_shoes(mats):
    rig = bpy.data.objects.get("Athlete_Rig")
    body = bpy.data.objects.get("Body_Base")
    if not rig or not body:
        print("Nejprve spusť základní skript atleta!")
        return []

    col = body.users_collection[0]
    created_items = []

    # 1. ZÁVODNÍ AERODYNAMICKÁ KOMBINÉZA (One-Piece SpeedSuit od kolen po ramena)
    suit = body.copy()
    suit.data = body.data.copy()
    suit.name = "Suit_AeroSpeedSuit_Pro"
    col.objects.link(suit)

    bm = bmesh.new()
    bm.from_mesh(suit.data)
    # Ponecháme oblast od stehen (Z=0.60) až po ramena (Z=1.53), bez paží (abs(X) <= 0.23)
    del_v = [v for v in bm.verts if not (0.60 <= v.co.z <= 1.53 and abs(v.co.x) <= 0.23)]
    bmesh.ops.delete(bm, geom=del_v, context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co += v.normal * 0.0055
    bm.to_mesh(suit.data)
    bm.free()
    suit.data.materials.clear()
    suit.data.materials.append(mats["AeroSuit"])
    created_items.append(suit)

    # 2. KOMPRESNÍ NÁVLEKY NA LÝTKA (Calf Sleeves) + POTÍTKA NA ZÁPĚSTÍ (Wristbands)
    sleeves = body.copy()
    sleeves.data = body.data.copy()
    sleeves.name = "Accessory_CalfSleeves_And_Wristbands"
    col.objects.link(sleeves)

    bm = bmesh.new()
    bm.from_mesh(sleeves.data)
    del_v2 = [
        v for v in bm.verts
        if not ((0.16 <= v.co.z <= 0.46) or (0.64 <= abs(v.co.x) <= 0.73 and 1.44 <= v.co.z <= 1.56))
    ]
    bmesh.ops.delete(bm, geom=del_v2, context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co += v.normal * 0.0045
    bm.to_mesh(sleeves.data)
    bm.free()
    sleeves.data.materials.clear()
    sleeves.data.materials.append(mats["Sleeve_Neon"])
    created_items.append(sleeves)

    # 3. DETAILNÍ ATLETICKÉ TRETRY SE 6 OCELOVÝMI HŘEBY POD ŠPIČKOU (Shoes_ProSpikes_Carbon)
    spikes_shoe = body.copy()
    spikes_shoe.data = body.data.copy()
    spikes_shoe.name = "Shoes_ProSpikes_Carbon"
    col.objects.link(spikes_shoe)

    bm = bmesh.new()
    bm.from_mesh(spikes_shoe.data)
    del_v3 = [v for v in bm.verts if v.co.z > 0.11]
    bmesh.ops.delete(bm, geom=del_v3, context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co += v.normal * 0.011

    # Přidání 6 ostrých 7mm ocelových hřebů (Pyramid Spikes) na špičku levé i pravé tretry!
    for sign_x in (-1.0, 1.0):
        spike_positions = [
            (0.095 * sign_x, -0.15, 0.004), (0.125 * sign_x, -0.15, 0.004),
            (0.088 * sign_x, -0.18, 0.004), (0.132 * sign_x, -0.18, 0.004),
            (0.100 * sign_x, -0.205, 0.004), (0.120 * sign_x, -0.205, 0.004)
        ]
        for sp_pos in spike_positions:
            m_spike = Matrix.Translation(sp_pos) @ Matrix.Rotation(math.radians(180), 4, 'X')
            res_sp = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.0028, radius2=0.0003, depth=0.009, matrix=m_spike)
            for v in res_sp['verts']:
                for f in v.link_faces:
                    f.material_index = 1

    bm.to_mesh(spikes_shoe.data)
    bm.free()
    spikes_shoe.data.materials.clear()
    assign_materials(spikes_shoe, [mats["Carbon"], mats["Steel_Spikes"]])
    created_items.append(spikes_shoe)

    # 4. OLYMPIJSKÁ ZLATÁ MEDAILE NA STUZE KOLEM KRKU (Accessory_OlympicMedal)
    medal_mesh = bpy.data.meshes.new("Mesh_OlympicMedal")
    medal_obj = bpy.data.objects.new("Accessory_OlympicMedal", medal_mesh)
    col.objects.link(medal_obj)
    assign_materials(medal_obj, [mats["Gold_Olympic"], mats["Omega_Red"]])

    bm = bmesh.new()
    # Zlatý kotouč medaile (průměr 85 mm, tloušťka 8 mm) na hrudi
    bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=0.0425, radius2=0.0425, depth=0.008,
                          matrix=Matrix.Translation((0, -0.152, 1.34)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(medal_mesh)
    bm.free()
    medal_obj.parent = rig
    vg = medal_obj.vertex_groups.new(name="Chest")
    vg.add(range(len(medal_mesh.vertices)), 1.0, 'REPLACE')
    am = medal_obj.modifiers.new(name="Armature", type='ARMATURE')
    am.object = rig
    created_items.append(medal_obj)

    print("Všechno profesionální oblečení, tretry s ocelovými hřeby a medaile byly vygenerovány!")
    return created_items

def export_stadium_equipment(equipment_objects, output_folder):
    os.makedirs(output_folder, exist_ok=True)

    # 1. Master collection FBX
    master_path = os.path.join(output_folder, "Stadium_Pro_Equipment.fbx")
    bpy.ops.object.select_all(action='DESELECT')
    for obj in equipment_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = equipment_objects[0]
    bpy.ops.export_scene.fbx(
        filepath=master_path,
        use_selection=True,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'MESH'},
        mesh_smooth_type='FACE'
    )
    print(f"Exported master stadium equipment to: {master_path}")

    # 2. Individual equipment FBXs
    for obj in equipment_objects:
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        filepath = os.path.join(output_folder, f"{obj.name}.fbx")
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
        print(f"Exported individual equipment: {filepath}")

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

    # 1. Setup Athlete base
    col = setup_unity_scene()
    base_mats = create_material_library()
    rig = create_unity_humanoid_rig(col)
    add_athletic_prop_bones()
    body = create_athletic_body(col, base_mats["Skin"])

    # 2. Create standard modular garments + accessories
    standard_garments = create_all_modular_assets(body, col, base_mats)
    accessories = add_skins_and_accessories()

    # 3. Create shaders and pro apparel / spikes
    pro_mats = create_procedural_athletic_shaders()
    pro_items = add_pro_apparel_and_spiked_shoes(pro_mats)

    # 4. Bind and weight transfer all garments, accessories, and pro apparel
    all_garments_and_props = standard_garments + accessories + [i for i in pro_items if i.name != "Accessory_OlympicMedal"]
    bind_and_transfer_weights(rig, body, all_garments_and_props)

    # 5. Build and export stadium equipment
    equipment_objects = build_complete_stadium_equipment(pro_mats)
    export_stadium_equipment(equipment_objects, models_dir)

    # 6. Export modular athlete and master FBX
    single_export = os.path.join(models_dir, "Modular_Athlete_Unity.fbx")
    export_for_unity(single_export)
    batch_export_modular_fbx(modular_athlete_dir)
    print("ALL STADIUM PRO EQUIPMENT AND ATHLETE APPAREL BUILT AND EXPORTED SUCCESSFULLY!")
