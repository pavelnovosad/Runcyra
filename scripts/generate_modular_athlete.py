import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix

# ==============================================================================
# 1. VYČIŠTĚNÍ SCÉNY A NASTAVENÍ JEDNOTEK PRO UNITY (Metry, 1.0 Scale)
# ==============================================================================
def setup_unity_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    
    # Hlavní kolekce pro export
    col = bpy.data.collections.new("Modular_Athlete_Export")
    scene.collection.children.link(col)
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[col.name]
    return col

# ==============================================================================
# 2. PBR MATERIÁLY (Kůže s SSS, látky, vlasy, obuv)
# ==============================================================================
def create_pbr_material(name, base_color, roughness=0.5, metallic=0.0, subsurface=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        # Kompatibilita pro Blender 3.x i 4.x/5.x Subsurface
        if "Subsurface Weight" in bsdf.inputs:
            bsdf.inputs["Subsurface Weight"].default_value = subsurface
        elif "Subsurface" in bsdf.inputs:
            bsdf.inputs["Subsurface"].default_value = subsurface
    return mat

def create_material_library():
    return {
        "Skin": create_pbr_material("MAT_Athlete_Skin", (0.78, 0.54, 0.42), roughness=0.42, subsurface=0.15),
        "Hair_Dark": create_pbr_material("MAT_Hair_Dark", (0.06, 0.05, 0.04), roughness=0.35),
        "Hair_Blonde": create_pbr_material("MAT_Hair_Blonde", (0.65, 0.48, 0.22), roughness=0.35),
        "Jersey_Red": create_pbr_material("MAT_Top_JerseyRed", (0.75, 0.08, 0.10), roughness=0.65),
        "Compression_Black": create_pbr_material("MAT_Top_CompBlack", (0.08, 0.08, 0.09), roughness=0.35),
        "Shorts_Navy": create_pbr_material("MAT_Bottom_ShortsNavy", (0.07, 0.11, 0.24), roughness=0.60),
        "TrackPants_Grey": create_pbr_material("MAT_Bottom_PantsGrey", (0.22, 0.23, 0.25), roughness=0.70),
        "Shoes_Neon": create_pbr_material("MAT_Shoes_SprintNeon", (0.15, 0.85, 0.25), roughness=0.30),
        "Shoes_White": create_pbr_material("MAT_Shoes_TrainerWhite", (0.90, 0.90, 0.92), roughness=0.45),
    }

# ==============================================================================
# 3. TVORBA UNITY MECANIM HUMANOID KOSTRY (Armature)
# ==============================================================================
def create_unity_humanoid_rig(collection):
    arm_data = bpy.data.armatures.new("Armature_Athlete")
    arm_obj = bpy.data.objects.new("Athlete_Rig", arm_data)
    collection.objects.link(arm_obj)
    
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode='EDIT')
    
    eb = arm_data.edit_bones
    
    def add_bone(name, head, tail, parent_name=None, connect=False):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent_name and parent_name in eb:
            b.parent = eb[parent_name]
            b.use_connect = connect
        return b

    # Páteř a hlava (výška atleta ~ 1.85 m)
    add_bone("Hips",       (0, 0, 1.00), (0, 0, 1.09))
    add_bone("Spine",      (0, 0, 1.09), (0, 0, 1.24), "Hips", True)
    add_bone("Chest",      (0, 0, 1.24), (0, 0, 1.42), "Spine", True)
    add_bone("UpperChest", (0, 0, 1.42), (0, 0, 1.54), "Chest", True)
    add_bone("Neck",       (0, 0, 1.54), (0, 0, 1.63), "UpperChest", True)
    add_bone("Head",       (0, 0, 1.63), (0, 0, 1.85), "Neck", True)

    # Končetiny (L a R symetricky podle jmenné konvence Unity Mecanim)
    for side, sign in [("L", 1.0), ("R", -1.0)]:
        # Ruce (T-Pose)
        add_bone(f"Shoulder.{side}",  (0.04 * sign, 0, 1.50), (0.19 * sign, 0, 1.50), "UpperChest", False)
        add_bone(f"UpperArm.{side}",  (0.19 * sign, 0, 1.50), (0.48 * sign, 0, 1.50), f"Shoulder.{side}", True)
        add_bone(f"LowerArm.{side}",  (0.48 * sign, 0, 1.50), (0.74 * sign, 0, 1.50), f"UpperArm.{side}", True)
        add_bone(f"Hand.{side}",      (0.74 * sign, 0, 1.50), (0.84 * sign, 0, 1.50), f"LowerArm.{side}", True)
        
        # Nohy
        add_bone(f"UpperLeg.{side}",  (0.11 * sign, 0, 1.00), (0.11 * sign, 0, 0.54), "Hips", False)
        add_bone(f"LowerLeg.{side}",  (0.11 * sign, 0, 0.54), (0.11 * sign, 0, 0.09), f"UpperLeg.{side}", True)
        add_bone(f"Foot.{side}",      (0.11 * sign, 0, 0.09), (0.11 * sign, -0.14, 0.03), f"LowerLeg.{side}", True)
        add_bone(f"Toes.{side}",      (0.11 * sign, -0.14, 0.03), (0.11 * sign, -0.22, 0.01), f"Foot.{side}", True)

    bpy.ops.object.mode_set(mode='OBJECT')
    arm_obj.show_in_front = True
    return arm_obj

# ==============================================================================
# 4. GENERÁTOR PROPORCIONÁLNÍHO ATLETICKÉHO TĚLA (Body_Base)
# ==============================================================================
def add_limb_capsule(bm, p1, p2, r1, r2, segments=16, rings=8):
    vec = Vector(p2) - Vector(p1)
    length = vec.length
    direction = vec.normalized()
    rot_quat = Vector((0, 0, 1)).rotation_difference(direction)
    
    prev_ring = None
    for i in range(rings + 1):
        t = i / rings
        z = t * length
        # Jemné svalové vyboulení uprostřed segmentu
        muscle_bulge = math.sin(t * math.pi) * 0.012
        radius = (r1 * (1 - t) + r2 * t) + muscle_bulge
        
        curr_ring = []
        for s in range(segments):
            angle = (s / segments) * 2 * math.pi
            local_pt = Vector((math.cos(angle) * radius, math.sin(angle) * radius, z))
            world_pt = Vector(p1) + (rot_quat @ local_pt)
            curr_ring.append(bm.verts.new(world_pt))
            
        if prev_ring:
            for s in range(segments):
                s_next = (s + 1) % segments
                bm.faces.new((prev_ring[s], prev_ring[s_next], curr_ring[s_next], curr_ring[s]))
        prev_ring = curr_ring

def create_athletic_body(collection, material):
    mesh = bpy.data.meshes.new("Mesh_Body_Base")
    obj = bpy.data.objects.new("Body_Base", mesh)
    collection.objects.link(obj)
    
    bm = bmesh.new()
    
    # Torzo (V-taper atletická postava: úzký pas, široký hrudník a ramena)
    torso_profile = [
        ((0, 0, 0.94), (0.15, 0.11)), # Pánev spodek
        ((0, 0, 1.02), (0.16, 0.12)), # Boky
        ((0, 0, 1.14), (0.14, 0.10)), # Úzký pas (břicho)
        ((0, 0, 1.28), (0.17, 0.12)), # Spodní hrudník
        ((0, 0, 1.40), (0.20, 0.14)), # Prsní svaly / latissimy
        ((0, 0, 1.51), (0.21, 0.12)), # Ramenní pletenec
        ((0, 0, 1.55), (0.07, 0.07)), # Spodek krku
        ((0, 0, 1.63), (0.065, 0.065))# Vršek krku
    ]
    
    segments = 24
    prev_ring = None
    for center, (rx, ry) in torso_profile:
        curr_ring = []
        for s in range(segments):
            ang = (s / segments) * 2 * math.pi
            v = bm.verts.new((center[0] + math.cos(ang)*rx, center[1] + math.sin(ang)*ry, center[2]))
            curr_ring.append(v)
        if prev_ring:
            for s in range(segments):
                sn = (s + 1) % segments
                bm.faces.new((prev_ring[s], prev_ring[sn], curr_ring[sn], curr_ring[s]))
        prev_ring = curr_ring

    # Hlava
    bmesh.ops.create_uvsphere(
        bm, u_segments=24, v_segments=16, radius=0.105,
        matrix=Matrix.Translation((0, -0.01, 1.74)) @ Matrix.Diagonal((0.88, 1.0, 1.12, 1.0))
    )

    # Paže a nohy (symetricky)
    for sign in (1.0, -1.0):
        # Rameno + Biceps/Triceps
        add_limb_capsule(bm, (0.19*sign, 0, 1.50), (0.48*sign, 0, 1.50), 0.068, 0.052)
        # Předloktí
        add_limb_capsule(bm, (0.48*sign, 0, 1.50), (0.74*sign, 0, 1.50), 0.050, 0.034)
        # Ruka
        add_limb_capsule(bm, (0.74*sign, 0, 1.50), (0.84*sign, 0, 1.50), 0.035, 0.025, rings=4)
        # Stehno (silný kvadriceps)
        add_limb_capsule(bm, (0.11*sign, 0, 0.98), (0.11*sign, 0, 0.54), 0.095, 0.065)
        # Lýtko
        add_limb_capsule(bm, (0.11*sign, 0, 0.54), (0.11*sign, 0, 0.09), 0.062, 0.038)
        # Chodidlo
        add_limb_capsule(bm, (0.11*sign, 0.03, 0.05), (0.11*sign, -0.21, 0.02), 0.045, 0.035, rings=5)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    # Vyhlazení + Subdivision pro organický povrch
    for poly in mesh.polygons:
        poly.use_smooth = True
    
    subsurf = obj.modifiers.new(name="Subsurf", type='SUBSURF')
    subsurf.levels = 1
    subsurf.render_levels = 2
    
    obj.data.materials.append(material)
    
    # Automatický UV Unwrap
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode='OBJECT')
    
    return obj

# ==============================================================================
# 5. GENERÁTOR MODULÁRNÍHO OBLEČENÍ, VLASŮ A BOT (Odvozeno z anatomie)
# ==============================================================================
def create_modular_garment_from_zone(
    base_body, collection, name, z_min, z_max, x_max=1.0, offset_thickness=0.006, material=None
):
    """
    Vytvoří kus oblečení vyříznutím příslušné anatomické zóny těla a jejím nafouknutím
    (Solidify/Displace), takže oblečení 100% sedí na těle a neprolíná se s kůží.
    """
    garment = base_body.copy()
    garment.data = base_body.data.copy()
    garment.name = name
    garment.data.name = f"Mesh_{name}"
    collection.objects.link(garment)
    
    bm = bmesh.new()
    bm.from_mesh(garment.data)
    
    verts_to_remove = [
        v for v in bm.verts
        if not (z_min <= v.co.z <= z_max and abs(v.co.x) <= x_max)
    ]
    bmesh.ops.delete(bm, geom=verts_to_remove, context='VERTS')
    
    # Posun podél normál, aby oblečení sedělo nad kůží
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for v in bm.verts:
        v.co += v.normal * offset_thickness
        
    bm.to_mesh(garment.data)
    bm.free()
    
    # Přidání tloušťky látky
    solid = garment.modifiers.new(name="ClothThickness", type='SOLIDIFY')
    solid.thickness = 0.003
    solid.offset = 1.0
    
    garment.data.materials.clear()
    if material:
        garment.data.materials.append(material)
        
    return garment

def create_all_modular_assets(base_body, collection, mats):
    modular_items = []
    
    # 1. Varianty vršků (Tops)
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Top_Singlet_Red",
        z_min=1.02, z_max=1.53, x_max=0.24, offset_thickness=0.005, material=mats["Jersey_Red"]
    ))
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Top_LongSleeve_Black",
        z_min=1.00, z_max=1.54, x_max=0.73, offset_thickness=0.007, material=mats["Compression_Black"]
    ))
    
    # 2. Varianty spodků (Bottoms)
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Bottom_Shorts_Navy",
        z_min=0.62, z_max=1.05, x_max=0.35, offset_thickness=0.006, material=mats["Shorts_Navy"]
    ))
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Bottom_TrackPants_Grey",
        z_min=0.11, z_max=1.05, x_max=0.35, offset_thickness=0.009, material=mats["TrackPants_Grey"]
    ))
    
    # 3. Varianty bot (Shoes)
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Shoes_SprintSpikes_Neon",
        z_min=0.00, z_max=0.12, x_max=0.35, offset_thickness=0.010, material=mats["Shoes_Neon"]
    ))
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Shoes_Trainers_White",
        z_min=0.00, z_max=0.15, x_max=0.35, offset_thickness=0.014, material=mats["Shoes_White"]
    ))
    
    # 4. Varianty vlasů (Hair)
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Hair_ShortCrop_Dark",
        z_min=1.73, z_max=1.88, x_max=0.20, offset_thickness=0.008, material=mats["Hair_Dark"]
    ))
    modular_items.append(create_modular_garment_from_zone(
        base_body, collection, "Hair_AthleticFade_Blonde",
        z_min=1.75, z_max=1.88, x_max=0.20, offset_thickness=0.015, material=mats["Hair_Blonde"]
    ))
    
    return modular_items

# ==============================================================================
# 6. AUTOMATICKÁ TVORBA SHRINK_* SHAPE KEYS NA TĚLE (Anti-Clipping BlendShapes)
# ==============================================================================
def create_body_shrink_shapekeys(body_obj):
    """
    Vytvoří na Body_Base sadu Shape Keys (BlendShapes pro Unity), které vtáhnou kůži
    podél normál dovnitř v konkrétních anatomických zónách.
    """
    bpy.context.view_layer.objects.active = body_obj
    
    # Pokud ještě neexistují Shape Keys, vytvoříme základní 'Basis'
    if not body_obj.data.shape_keys:
        body_obj.shape_key_add(name="Basis", from_mix=False)

    shrink_zones = [
        ("Shrink_Torso",     1.04, 1.52, 0.00, 0.22, 0.012, 0.04), # Hrudník a břicho (dresy, tílka)
        ("Shrink_Arms",      1.42, 1.58, 0.20, 0.72, 0.010, 0.03), # Paže a předloktí (dlouhé rukávy)
        ("Shrink_UpperLegs", 0.56, 1.03, 0.00, 0.35, 0.012, 0.04), # Pánev a stehna (šortky)
        ("Shrink_LowerLegs", 0.11, 0.56, 0.00, 0.35, 0.010, 0.03), # Kolena a lýtka (tepláky, podkolenky)
        ("Shrink_Feet",      0.00, 0.11, 0.00, 0.35, 0.016, 0.02), # Chodidla a prsty (tretry, tenisky)
    ]

    mesh = body_obj.data
    basis_verts = body_obj.data.shape_keys.key_blocks["Basis"].data

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    vert_normals = [v.normal.copy() for v in bm.verts]
    bm.free()

    for name, z_min, z_max, x_min, x_max, shrink_dist, falloff in shrink_zones:
        if name in body_obj.data.shape_keys.key_blocks:
            sk = body_obj.data.shape_keys.key_blocks[name]
        else:
            sk = body_obj.shape_key_add(name=name, from_mix=False)
            
        sk.value = 0.0

        for i, v_basis in enumerate(basis_verts):
            co = v_basis.co
            abs_x = abs(co.x)

            if (z_min <= co.z <= z_max) and (x_min <= abs_x <= x_max):
                weight_z = 1.0
                if co.z - z_min < falloff:
                    weight_z = (co.z - z_min) / falloff
                elif z_max - co.z < falloff:
                    weight_z = (z_max - co.z) / falloff

                sk.data[i].co = co - (vert_normals[i] * (shrink_dist * max(0.0, min(1.0, weight_z))))
            else:
                sk.data[i].co = co.copy()

    print("Shape Keys pro skrývání kůže pod oblečením byly úspěšně vytvořeny!")

# ==============================================================================
# 7. MORPH SHAPE KEYS PRO TĚLO I OBLEČENÍ (Muscular, Lean, BroadShoulders)
# ==============================================================================
def add_athletic_morph_shapekeys(obj):
    """
    Přidá na objekt (tělo i kusy oblečení) morfovací Shape Keys:
    - Morph_Muscular: Zvětší objem prsních svalů, ramen, bicepsů, stehen a lýtek.
    - Morph_LeanRunner: Zeštíhlí pas, boky a končetiny (maratonec / vytrvalec).
    - Morph_BroadShoulders: Rozšíří V-taper horní poloviny těla.
    """
    if obj.type != 'MESH':
        return

    bpy.context.view_layer.objects.active = obj
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)

    mesh = obj.data
    basis_verts = mesh.shape_keys.key_blocks["Basis"].data

    # Výpočet normál vrcholů pro přirozené nafouknutí/zeštíhlení svalů
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    normals = [v.normal.copy() for v in bm.verts]
    bm.free()

    def get_or_create_key(name):
        if name in mesh.shape_keys.key_blocks:
            sk = mesh.shape_keys.key_blocks[name]
        else:
            sk = obj.shape_key_add(name=name, from_mix=False)
        sk.value = 0.0
        return sk

    # 1. MORPH: MUSCULAR (Sprinter / Desetibojař - nárůst svalového objemu)
    sk_musc = get_or_create_key("Morph_Muscular")
    for i, vb in enumerate(basis_verts):
        co = vb.co
        n = normals[i]
        offset = 0.0

        # Hrudník, ramena a paže (Z: 1.25 až 1.56)
        if 1.25 <= co.z <= 1.56:
            offset = 0.018 * math.sin(((co.z - 1.25) / 0.31) * math.pi)
        # Stehna a hýždě (Z: 0.55 až 1.02)
        elif 0.55 <= co.z <= 1.02:
            offset = 0.022 * math.sin(((co.z - 0.55) / 0.47) * math.pi)
        # Lýtka (Z: 0.18 až 0.52)
        elif 0.18 <= co.z <= 0.52:
            offset = 0.012 * math.sin(((co.z - 0.18) / 0.34) * math.pi)

        sk_musc.data[i].co = co + (n * offset)

    # 2. MORPH: LEAN RUNNER (Maratonec - štíhlá šlachovitá postava)
    sk_lean = get_or_create_key("Morph_LeanRunner")
    for i, vb in enumerate(basis_verts):
        co = vb.co
        n = normals[i]
        # Zeštíhlení trupu a končetin (mimo hlavu a chodidla)
        if 0.15 <= co.z <= 1.55:
            sk_lean.data[i].co = co - (n * 0.010)
        else:
            sk_lean.data[i].co = co.copy()

    # 3. MORPH: BROAD SHOULDERS (Rozšíření ramen a horního hrudníku do stran)
    sk_broad = get_or_create_key("Morph_BroadShoulders")
    for i, vb in enumerate(basis_verts):
        co = vb.co.copy()
        if 1.20 <= co.z <= 1.58:
            factor = (co.z - 1.20) / 0.38
            co.x *= (1.0 + 0.12 * factor) # Rozšíření v ose X až o 12 %
        sk_broad.data[i].co = co

def apply_morphs_to_entire_character():
    rig = bpy.data.objects.get("Athlete_Rig")
    for obj in bpy.data.objects:
        if obj.type == 'MESH' and (obj.name == "Body_Base" or (rig and obj.parent == rig)):
            add_athletic_morph_shapekeys(obj)
    print("Morfovací Shape Keys byly přidány na tělo i všechno oblečení!")

# ==============================================================================
# PŘIDÁNÍ KOSTÍ PRO ATLETICKÉ NÁČINÍ (Oštěp, Koule, Disk, Tyč, Kolík)
# ==============================================================================
def add_athletic_prop_bones():
    rig = bpy.data.objects.get("Athlete_Rig")
    if not rig:
        return

    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    eb = rig.data.edit_bones

    for side, sign in [("L", 1.0), ("R", -1.0)]:
        hand_bone = eb.get(f"Hand.{side}")
        prop_name = f"Prop_Hand.{side}"
        if hand_bone and prop_name not in eb:
            b = eb.new(prop_name)
            # Umístění přesně do středu dlaně pro držení oštěpu, koule nebo tyče
            b.head = Vector((0.79 * sign, -0.02, 1.49))
            b.tail = Vector((0.79 * sign, -0.12, 1.49))
            b.parent = hand_bone
            b.use_connect = False
            b.use_deform = False # Nedeformuje kůži, slouží jako čistý Socket v Unity!

    bpy.ops.object.mode_set(mode='OBJECT')
    print("Přidány úchytné kosti Prop_Hand.L a Prop_Hand.R pro sportovní náčiní.")

# ==============================================================================
# SHAPE KEYS PRO ZADÝCHÁNÍ PO SPRINTU A ZATNUTÍ SVALŮ PŘI ODHODU/SKOKU
# ==============================================================================
def add_exertion_shapekeys(obj):
    if obj.type != 'MESH':
        return

    bpy.context.view_layer.objects.active = obj
    if not obj.data.shape_keys:
        obj.shape_key_add(name="Basis", from_mix=False)

    mesh = obj.data
    basis = mesh.shape_keys.key_blocks["Basis"].data

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bm.verts.ensure_lookup_table()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    normals = [v.normal.copy() for v in bm.verts]
    bm.free()

    # A) BREATH_HEAVY (Zvedání hrudníku a břicha při těžkém oddechování po sprintu)
    sk_breath = mesh.shape_keys.key_blocks.get("Breath_Heavy") or obj.shape_key_add(name="Breath_Heavy", from_mix=False)
    sk_breath.value = 0.0
    for i, vb in enumerate(basis):
        co = vb.co
        # Přední část hrudníku a břicha (Y < 0 v naší orientaci předku)
        if 1.12 <= co.z <= 1.50 and co.y < 0.02:
            chest_factor = math.sin(((co.z - 1.12) / 0.38) * math.pi)
            sk_breath.data[i].co = co + (normals[i] * (0.016 * chest_factor)) + Vector((0, 0, 0.006 * chest_factor))
        else:
            sk_breath.data[i].co = co.copy()

    # B) FLEX_EFFORT (Zatnutí bicepsů, ramen, prsních svalů a stehen při hodu/odrazu)
    sk_flex = mesh.shape_keys.key_blocks.get("Flex_Effort") or obj.shape_key_add(name="Flex_Effort", from_mix=False)
    sk_flex.value = 0.0
    for i, vb in enumerate(basis):
        co = vb.co
        bump = 0.0
        # Paže a ramena (biceps/triceps při hodu oštěpem/koulí)
        if 1.42 <= co.z <= 1.58 and 0.18 <= abs(co.x) <= 0.68:
            bump = 0.011
        # Stehna a lýtka (při odrazu do dálky/výšky)
        elif 0.22 <= co.z <= 0.96:
            bump = 0.009
        sk_flex.data[i].co = co + (normals[i] * bump)

# ==============================================================================
# VERTEX COLOR MASKA (R = Pot, G = Písek z doskočiště, B = Magnézium na rukou)
# ==============================================================================
def bake_athletic_fx_vertex_colors(obj):
    if obj.type != 'MESH':
        return

    mesh = obj.data
    if "Athletic_FX_Mask" not in mesh.color_attributes:
        color_attr = mesh.color_attributes.new(
            name="Athletic_FX_Mask",
            type='BYTE_COLOR',
            domain='CORNER'
        )
    else:
        color_attr = mesh.color_attributes["Athletic_FX_Mask"]

    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v_idx = mesh.loops[loop_idx].vertex_index
            co = mesh.vertices[v_idx].co

            # R = POT (Čelo, krk, hrudník, horní záda, podpaží)
            sweat = 0.0
            if 1.20 <= co.z <= 1.82 and abs(co.x) <= 0.26:
                sweat = 1.0

            # G = PÍSEK ZE SKOKU DALEKÉHO (Boty, lýtka, stehna, hýždě a spodní záda)
            sand = 0.0
            if co.z <= 0.95:
                sand = max(0.2, 1.0 - (co.z / 1.05))
            elif 0.95 < co.z <= 1.35 and co.y > 0.0: # Zadní strana dresu po dopadu do písku
                sand = 0.75

            # B = MAGNÉZIUM / KŘÍDA (Dlaně a prsty pro oštěp, kouli, disk a tyč)
            chalk = 0.0
            if abs(co.x) >= 0.72 and 1.40 <= co.z <= 1.58:
                chalk = 1.0

            color_attr.data[loop_idx].color = (sweat, sand, chalk, 1.0)

def setup_all_athletic_features():
    add_athletic_prop_bones()
    rig = bpy.data.objects.get("Athlete_Rig")
    for obj in bpy.data.objects:
        if obj.type == 'MESH' and (obj.name == "Body_Base" or (rig and obj.parent == rig)):
            add_exertion_shapekeys(obj)
            bake_athletic_fx_vertex_colors(obj)
    print("Atletické efekty (Prop kosti, Dýchání, Zatínání svalů a Vertex masky) jsou připraveny!")

# ==============================================================================
# 8. SKINNING & AUTOMATICKÝ PŘENOS VAH (Data Transfer z Těla na Oblečení)
# ==============================================================================
def bind_and_transfer_weights(armature_obj, base_body, modular_items):
    """
    Klíčový krok pro Unity:
    1. Aplikuje vizuální modifikátory (Subsurf, Solidify).
    2. Naváže tělo (Body_Base) na kostru pomocí Automatic Weights.
    3. Zkopíruje přesné váhy kostí z těla na každý kus oblečení pomocí Data Transfer a aplikuje ho.
    4. Vytvoří Shrink_* Shape Keys na odstrojeném těle.
    5. Vytvoří společné Morph_* Shape Keys na těle i na všech kusech oblečení.
    6. Vytvoří exertion Shape Keys (Breath_Heavy, Flex_Effort) na těle i na všech kusech oblečení.
    7. Vytvoří vertex color masky (Athletic_FX_Mask).
    """
    # 1. Aplikace vizuálních modifikátorů před váhováním a tvorbou Shape Keys
    for obj in [base_body] + modular_items:
        bpy.context.view_layer.objects.active = obj
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # 2. Parent Body_Base -> Armature s Automatic Weights
    bpy.ops.object.select_all(action='DESELECT')
    base_body.select_set(True)
    armature_obj.select_set(True)
    bpy.context.view_layer.objects.active = armature_obj
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')

    # 3. Přenos vah (Weight Transfer) na všechny kusy oblečení, bot a vlasů
    for item in modular_items:
        item.parent = armature_obj
        
        # Zkopírování Vertex Groups (váhy kostí) z Body_Base
        dt_mod = item.modifiers.new(name="TransferBodyWeights", type='DATA_TRANSFER')
        dt_mod.object = base_body
        dt_mod.use_vert_data = True
        dt_mod.data_types_verts = {'VGROUP_WEIGHTS'}
        dt_mod.vert_mapping = 'POLYINTERP_NEAREST'
        
        bpy.context.view_layer.objects.active = item
        bpy.ops.object.datalayout_transfer(modifier=dt_mod.name)
        bpy.ops.object.modifier_apply(modifier=dt_mod.name)
        
        # Přidání Armature modifikátoru napojeného na stejnou kostru
        arm_mod = item.modifiers.new(name="Armature", type='ARMATURE')
        arm_mod.object = armature_obj

    # 4. Vytvoření Shrink_* Shape Keys na těle (pro zamezení prolínání)
    create_body_shrink_shapekeys(base_body)

    # 5. Vytvoření společných Morph_* Shape Keys na těle i všech kusech oblečení
    for obj in [base_body] + modular_items:
        add_athletic_morph_shapekeys(obj)

    # 6. Vytvoření exertion Shape Keys (Breath_Heavy, Flex_Effort) na těle i všech kusech oblečení
    for obj in [base_body] + modular_items:
        add_exertion_shapekeys(obj)

    # 7. Vytvoření vertex color masky (Athletic_FX_Mask) na těle i všech kusech oblečení
    for obj in [base_body] + modular_items:
        bake_athletic_fx_vertex_colors(obj)

# ==============================================================================
# 9. EXPORT DO JEDNOHO UNITY FBX
# ==============================================================================
def export_for_unity(filepath):
    os.makedirs(os.path.dirname(os.path.abspath(filepath)), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=filepath,
        use_selection=False,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'ARMATURE', 'MESH'},
        use_mesh_modifiers=True,
        mesh_smooth_type='FACE',
        add_leaf_bones=False, # Důležité pro čistý Unity Mecanim rig!
        primary_bone_axis='Y',
        secondary_bone_axis='X',
        armature_nodetype='NULL'
    )
    print(f"Exported FBX to: {filepath} ({os.path.getsize(filepath):,d} bytes)")

# ==============================================================================
# 10. HROMADNÝ FBX EXPORT JEDNOTLIVÝCH KUSŮ (Batch Export)
# ==============================================================================
def batch_export_modular_fbx(export_folder="//Unity_Modular_Exports/"):
    abs_folder = bpy.path.abspath(export_folder)
    os.makedirs(abs_folder, exist_ok=True)
    
    rig = bpy.data.objects.get("Athlete_Rig")
    body = bpy.data.objects.get("Body_Base")
    if not rig or not body:
        print("Chyba: Nenalezen 'Athlete_Rig' nebo 'Body_Base'.")
        return []

    exported_files = []

    def export_subset(objects_to_export, filename):
        bpy.ops.object.select_all(action='DESELECT')
        for obj in objects_to_export:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = rig
        
        filepath = os.path.join(abs_folder, filename)
        bpy.ops.export_scene.fbx(
            filepath=filepath,
            use_selection=True,
            apply_scale_options='FBX_SCALE_UNITS',
            axis_forward='-Z',
            axis_up='Y',
            use_space_transform=True,
            bake_space_transform=True,
            object_types={'ARMATURE', 'MESH'},
            use_mesh_modifiers=True,
            mesh_smooth_type='FACE',
            add_leaf_bones=False,
            primary_bone_axis='Y',
            secondary_bone_axis='X',
            armature_nodetype='NULL'
        )
        print(f"Vyexportováno: {filepath} ({os.path.getsize(filepath):,d} bytes)")
        exported_files.append(filepath)

    # 1. Export základní postavy (Kostra + Tělo)
    export_subset([rig, body], "Athlete_Base.fbx")

    # 2. Export každého kusu oblečení/vlasů/bot do samostatného FBX
    for obj in bpy.data.objects:
        if obj.type == 'MESH' and obj != body and obj.parent == rig:
            export_subset([rig, obj], f"Item_{obj.name}.fbx")

    return exported_files

# ==============================================================================
# SPUŠTĚNÍ CELÉHO PIPELINE
# ==============================================================================
def build_complete_athlete(single_export_path=None, batch_export_folder=None):
    col = setup_unity_scene()
    mats = create_material_library()
    rig = create_unity_humanoid_rig(col)
    add_athletic_prop_bones()
    body = create_athletic_body(col, mats["Skin"])
    garments = create_all_modular_assets(body, col, mats)
    bind_and_transfer_weights(rig, body, garments)
    print("Modulární atlet připraven!")

    if single_export_path:
        export_for_unity(single_export_path)

    if batch_export_folder:
        batch_export_modular_fbx(batch_export_folder)

if __name__ == "__main__":
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    single_export = os.path.join(project_root, "unity", "Assets", "Resources", "Models", "Modular_Athlete_Unity.fbx")
    batch_folder = os.path.join(project_root, "unity", "Assets", "Resources", "Models", "Modular_Athlete")
    build_complete_athlete(single_export, batch_folder)
