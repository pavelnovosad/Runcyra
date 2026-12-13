import bpy
import bmesh
import math
import random
import os
import uuid
from mathutils import Vector, Matrix

# ==============================================================================
# 1. TOP PROCEDURÁLNÍ PBR MATERIÁLY (Žhavá láva, Sníh na horách, Kostková dlažba, Hlína)
# ==============================================================================
def create_lab_and_park_materials():
    mats = {}

    def base_mat(name, color, roughness=0.5, metallic=0.0):
        if name in bpy.data.materials:
            return bpy.data.materials[name]
        m = bpy.data.materials.new(name=name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*color, 1.0)
            bsdf.inputs["Roughness"].default_value = roughness
            bsdf.inputs["Metallic"].default_value = metallic
        return m

    # --------------------------------------------------------------------------
    # A) TEKOUCÍ HORKÁ LÁVA (Černá čedičová krusta + 1100°C žhnoucí pukliny s HDR Emisí)
    # --------------------------------------------------------------------------
    mat_lava = base_mat("MAT_Lab_MoltenLava_Hot", (0.04, 0.03, 0.03), roughness=0.85)
    n_l = mat_lava.node_tree.nodes
    l_l = mat_lava.node_tree.links
    bsdf_l = n_l.get("Principled BSDF")

    vor_lava = n_l.new("ShaderNodeTexVoronoi")
    vor_lava.feature = 'DISTANCE_TO_EDGE' # Vytváří žhavé praskliny mezi chladnoucími krami lávy!
    vor_lava.inputs["Scale"].default_value = 6.5

    noise_lava = n_l.new("ShaderNodeTexNoise")
    noise_lava.inputs["Scale"].default_value = 12.0
    noise_lava.inputs["Distortion"].default_value = 1.8

    ramp_lava = n_l.new("ShaderNodeValToRGB")
    ramp_lava.color_ramp.elements[0].position = 0.02
    ramp_lava.color_ramp.elements[0].color = (1.0, 0.85, 0.20, 1.0) # 1150 °C bílo-žluté jádro pukliny
    emp_mid = ramp_lava.color_ramp.elements.new(0.18)
    emp_mid.color = (0.98, 0.22, 0.02, 1.0)                         # 900 °C žhavě oranžovo-červená láva
    ramp_lava.color_ramp.elements[-1].position = 0.42
    ramp_lava.color_ramp.elements[-1].color = (0.03, 0.03, 0.04, 1.0)# Ztuhlá tmavá čedičová krusta na povrchu

    bump_lava = n_l.new("ShaderNodeBump")
    bump_lava.inputs["Strength"].default_value = 0.85

    l_l.new(noise_lava.outputs["Fac"], vor_lava.inputs["Vector"])
    l_l.new(vor_lava.outputs["Distance"], ramp_lava.inputs["Fac"])
    l_l.new(ramp_lava.outputs["Color"], bsdf_l.inputs["Base Color"])
    if "Emission Color" in bsdf_l.inputs:
        l_l.new(ramp_lava.outputs["Color"], bsdf_l.inputs["Emission Color"])
        bsdf_l.inputs["Emission Strength"].default_value = 14.0 # Vysoký jas pro sálající horko (Bloom)
    elif "Emission" in bsdf_l.inputs:
        l_l.new(ramp_lava.outputs["Color"], bsdf_l.inputs["Emission"])
    l_l.new(vor_lava.outputs["Distance"], bump_lava.inputs["Height"])
    l_l.new(bump_lava.outputs["Normal"], bsdf_l.inputs["Normal"])
    mats["Lava"] = mat_lava

    # --------------------------------------------------------------------------
    # B) HORSKÝ SNÍH A SKÁLA (Automatické pokrytí sněhem podle sklonu svahu a výšky)
    # --------------------------------------------------------------------------
    mat_snow = base_mat("MAT_Mountain_SnowAndGranite", (0.92, 0.95, 0.98), roughness=0.32)
    n_m = mat_snow.node_tree.nodes
    l_m = mat_snow.node_tree.links
    bsdf_m = n_m.get("Principled BSDF")

    geom = n_m.new("ShaderNodeNewGeometry")
    sep_xyz = n_m.new("ShaderNodeSeparateXYZ")
    ramp_slope = n_m.new("ShaderNodeValToRGB")
    # Strmé stěny (Normal.Z < 0.62) jsou tmavá žula, mírnější svahy (Normal.Z > 0.68) pokrývá čistý sníh
    ramp_slope.color_ramp.elements[0].position = 0.58
    ramp_slope.color_ramp.elements[0].color = (0.22, 0.23, 0.26, 1.0) # Skalní masiv
    ramp_slope.color_ramp.elements[1].position = 0.68
    ramp_slope.color_ramp.elements[1].color = (0.94, 0.97, 1.00, 1.0) # Alpský sníh s modravým stínem

    l_m.new(geom.outputs["Normal"], sep_xyz.inputs["Vector"])
    l_m.new(sep_xyz.outputs["Z"], ramp_slope.inputs["Fac"])
    l_m.new(ramp_slope.outputs["Color"], bsdf_m.inputs["Base Color"])
    mats["MountainSnow"] = mat_snow

    # --------------------------------------------------------------------------
    # C) KAMENNÁ KOSTKOVANÁ DLAŽBA (Žulové kočičí hlavy se spárami a mechem)
    # --------------------------------------------------------------------------
    mat_cobble = base_mat("MAT_Park_Cobblestone_Path", (0.45, 0.46, 0.48), roughness=0.62)
    n_c = mat_cobble.node_tree.nodes
    l_c = mat_cobble.node_tree.links
    bsdf_c = n_c.get("Principled BSDF")

    brick = n_c.new("ShaderNodeTexBrick")
    brick.inputs["Scale"].default_value = 35.0
    brick.inputs["Mortar Size"].default_value = 0.045
    brick.inputs["Mortar Smooth"].default_value = 0.25
    brick.inputs["Color1"].default_value = (0.48, 0.49, 0.52, 1.0) # Světlejší žulová kostka
    brick.inputs["Color2"].default_value = (0.34, 0.36, 0.39, 1.0) # Tmavší čedičová kostka
    brick.inputs["Mortar"].default_value = (0.16, 0.22, 0.12, 1.0) # Spára s jemným mechem

    bump_c = n_c.new("ShaderNodeBump")
    bump_c.inputs["Strength"].default_value = 0.75

    l_c.new(brick.outputs["Color"], bsdf_c.inputs["Base Color"])
    l_c.new(brick.outputs["Fac"], bump_c.inputs["Height"])
    l_c.new(bump_c.outputs["Normal"], bsdf_c.inputs["Normal"])
    mats["Cobblestone"] = mat_cobble

    # --------------------------------------------------------------------------
    # D) HLINĚNÁ PARKOVÁ CESTIČKA (Udusaná zemina s kamínky)
    # --------------------------------------------------------------------------
    mat_dirt = base_mat("MAT_Park_DirtPath_Natural", (0.38, 0.27, 0.17), roughness=0.82)
    n_d = mat_dirt.node_tree.nodes
    l_d = mat_dirt.node_tree.links
    bsdf_d = n_d.get("Principled BSDF")

    noise_d = n_d.new("ShaderNodeTexNoise")
    noise_d.inputs["Scale"].default_value = 85.0
    noise_d.inputs["Detail"].default_value = 14.0
    bump_d = n_d.new("ShaderNodeBump")
    bump_d.inputs["Strength"].default_value = 0.45

    l_d.new(noise_d.outputs["Fac"], bump_d.inputs["Height"])
    l_d.new(bump_d.outputs["Normal"], bsdf_d.inputs["Normal"])
    mats["DirtPath"] = mat_dirt

    # Ostatní materiály (Litinová černá, Dubové dřevo lavičky, Žhnoucí sklo lucerny, Kámen fontány)
    mats["CastIron"]  = base_mat("MAT_Bench_CastIron", (0.10, 0.11, 0.12), roughness=0.35, metallic=0.90)
    mats["OakWood"]   = base_mat("MAT_Bench_OakSlats", (0.48, 0.28, 0.12), roughness=0.52)
    mats["LampGlass"] = base_mat("MAT_Lamp_WarmGlow", (1.00, 0.86, 0.55), roughness=0.10)
    lamp_bsdf = mats["LampGlass"].node_tree.nodes.get("Principled BSDF")
    if lamp_bsdf:
        if "Emission Color" in lamp_bsdf.inputs:
            lamp_bsdf.inputs["Emission Color"].default_value = (1.0, 0.82, 0.45, 1.0)
            lamp_bsdf.inputs["Emission Strength"].default_value = 6.0
        elif "Emission" in lamp_bsdf.inputs:
            lamp_bsdf.inputs["Emission"].default_value = (1.0, 0.82, 0.45, 1.0)
    mats["Stone"] = base_mat("MAT_Fountain_Travertine", (0.78, 0.75, 0.68), roughness=0.45)
    mats["FountainWater"] = base_mat("MAT_Fountain_WaterSurface", (0.14, 0.44, 0.56), roughness=0.04, metallic=0.15)
    fw_bsdf = mats["FountainWater"].node_tree.nodes.get("Principled BSDF")
    if fw_bsdf and "Alpha" in fw_bsdf.inputs:
        fw_bsdf.inputs["Alpha"].default_value = 0.82

    return mats

# ==============================================================================
# 2. MODELOVÁNÍ LÁVY U LABORATOŘE, ZASNĚŽENÝCH HOR, FONTÁNY, LAVIČEK, LAMP A CEST
# ==============================================================================
def build_lab_mountains_and_park_props():
    # Remove existing objects with target names
    target_names = [
        "Lab_MoltenLava_Stream", "Background_Snowy_Mountains", "Park_Ornamental_Fountain",
        "Park_Bench_CastIron_Oak", "Park_StreetLamp_Lantern",
        "Park_Path_Cobblestone_Segment", "Park_Path_DirtTrail_Segment"
    ]
    for name in target_names:
        old_obj = bpy.data.objects.get(name)
        if old_obj:
            bpy.data.objects.remove(old_obj, do_unlink=True)

    col_name = "Lab_Mountains_And_Park_Props"
    col = bpy.data.collections.get(col_name) or bpy.data.collections.new(col_name)
    if col_name not in bpy.context.scene.collection.children:
        bpy.context.scene.collection.children.link(col)

    mats = create_lab_and_park_materials()

    # --------------------------------------------------------------------------
    # 1. TEKOUCÍ HORKÁ LÁVA U LABORATOŘE (Lab_MoltenLava_River + sopečné břehy)
    # --------------------------------------------------------------------------
    lava_mesh = bpy.data.meshes.new("Mesh_Lab_MoltenLava")
    lava_obj = bpy.data.objects.new("Lab_MoltenLava_Stream", lava_mesh)
    col.objects.link(lava_obj)
    lava_obj.data.materials.append(mats["Lava"])

    bm = bmesh.new()
    # Koryto husté rozžhavené lávy s vybouleným středem proudu (délka 35 m, šířka 4.5 m)
    l_steps, w_steps = 40, 14
    grid = []
    for l in range(l_steps + 1):
        y = (l / l_steps - 0.5) * 35.0
        row = []
        for w in range(w_steps + 1):
            u = (w / w_steps) - 0.5
            x = u * 4.5 + math.sin(y * 0.25) * 1.8
            # Viskózní vyboulení horké lávy uprostřed koryta + vlnění
            z = math.cos(u * math.pi) * 0.22 + math.sin(y * 1.4 + u * 4.0) * 0.05
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)

    for l in range(l_steps):
        for w in range(w_steps):
            bm.faces.new((grid[l][w], grid[l][w+1], grid[l+1][w+1], grid[l+1][w]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(lava_mesh)
    bm.free()
    for p in lava_mesh.polygons: p.use_smooth = True

    # --------------------------------------------------------------------------
    # 2. ZASNĚŽENÉ HORSKÉ ŠTÍTY V POZADÍ (Mountain_Snowy_Range)
    # --------------------------------------------------------------------------
    mnt_mesh = bpy.data.meshes.new("Mesh_Snowy_MountainRange")
    mnt_obj = bpy.data.objects.new("Background_Snowy_Mountains", mnt_mesh)
    col.objects.link(mnt_obj)
    mnt_obj.data.materials.append(mats["MountainSnow"])

    bm = bmesh.new()
    res_x, res_y = 64, 64
    size_m = 180.0
    m_grid = []
    random.seed(108)

    for iy in range(res_y + 1):
        row = []
        ny = (iy / res_y) - 0.5
        for ix in range(res_x + 1):
            nx = (ix / res_x) - 0.5
            dist_from_ridge = abs(ny + math.sin(nx * 4.5) * 0.15)
            # Ostrý alpský hřeben s bočními žleby a vrcholy do výšky 55 m
            base_peak = max(0.0, (0.5 - dist_from_ridge) * 2.0) ** 1.4 * 55.0
            detail = (math.sin(nx * 22.0) * math.cos(ny * 22.0) * 3.5) + (math.sin(nx * 55.0 + ny * 48.0) * 1.2)
            height = max(0.0, base_peak + detail * (base_peak / 35.0))
            row.append(bm.verts.new((nx * size_m, ny * size_m, height)))
        m_grid.append(row)

    for iy in range(res_y):
        for ix in range(res_x):
            bm.faces.new((m_grid[iy][ix], m_grid[iy][ix+1], m_grid[iy+1][ix+1], m_grid[iy+1][ix]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mnt_mesh)
    bm.free()
    for p in mnt_mesh.polygons: p.use_smooth = True

    # --------------------------------------------------------------------------
    # 3. TRYSKAJÍCÍ PARKOVÁ FONTÁNKA (Park_Ornamental_Fountain_2Tier + vodní hladiny a drážkovaný sloup)
    # --------------------------------------------------------------------------
    fnt_mesh = bpy.data.meshes.new("Mesh_Park_Fountain")
    fnt_obj = bpy.data.objects.new("Park_Ornamental_Fountain", fnt_mesh)
    col.objects.link(fnt_obj)
    fnt_obj.data.materials.append(mats["Stone"])
    fnt_obj.data.materials.append(mats["CastIron"])
    fnt_obj.data.materials.append(mats["FountainWater"])

    bm = bmesh.new()
    # Spodní kamenná nádrž (průměr 4.2 m, výška obruby 0.45 m)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=2.15, radius2=2.05, depth=0.45,
                          matrix=Matrix.Translation((0, 0, 0.225)))
    # Středový sloup a horní chrličová mísa (ve výšce 1.35 m a 2.10 m)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.35, radius2=0.22, depth=2.10,
                          matrix=Matrix.Translation((0, 0, 1.05)))
    bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=0.95, radius2=1.15, depth=0.22,
                          matrix=Matrix.Translation((0, 0, 1.35)))
    # Vrcholový ozdobný kanelovaný nástavec (Finial)
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.18, radius2=0.04, depth=0.24,
                          matrix=Matrix.Translation((0, 0, 2.22)))
    # 8 drážkovaných žeber středového sloupu
    for i in range(8):
        ang = (i / 8.0) * 2 * math.pi
        rib_m = Matrix.Translation((math.cos(ang) * 0.28, math.sin(ang) * 0.28, 0.90)) @ Matrix.Diagonal((0.055, 0.055, 1.25, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=rib_m)
    # 8 obvodových trysek pro šikmé vodní paprsky
    for i in range(8):
        ang = (i / 8.0) * 2 * math.pi
        m_nozzle = Matrix.Translation((math.cos(ang)*1.75, math.sin(ang)*1.75, 0.46))
        res_n = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.04, radius2=0.02, depth=0.12, matrix=m_nozzle)
        for v in res_n['verts']:
            for f in v.link_faces: f.material_index = 1
    # Lesklé vodní hladiny ve spodní nádrži a horní míse
    res_w1 = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=1.96, radius2=1.96, depth=0.03,
                                   matrix=Matrix.Translation((0, 0, 0.39)))
    for v in res_w1['verts']:
        for f in v.link_faces: f.material_index = 2
    res_w2 = bmesh.ops.create_cone(bm, cap_ends=True, segments=28, radius1=1.06, radius2=1.06, depth=0.025,
                                   matrix=Matrix.Translation((0, 0, 1.43)))
    for v in res_w2['verts']:
        for f in v.link_faces: f.material_index = 2

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(fnt_mesh)
    bm.free()
    for p in fnt_mesh.polygons:
        p.use_smooth = True

    # --------------------------------------------------------------------------
    # 4. DETAILNÍ PARKOVÁ LAVIČKA (12 dubových latí + kované litinové bočnice)
    # --------------------------------------------------------------------------
    bnc_mesh = bpy.data.meshes.new("Mesh_Park_Bench_Detailed")
    bnc_obj = bpy.data.objects.new("Park_Bench_CastIron_Oak", bnc_mesh)
    col.objects.link(bnc_obj)
    bnc_obj.data.materials.append(mats["OakWood"])
    bnc_obj.data.materials.append(mats["CastIron"])

    bm = bmesh.new()
    # 6 dubových latí sedáku (šířka lavičky 1.80 m, výška sedáku 0.44 m)
    for i in range(6):
        y_pos = -0.18 + i * 0.068
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, y_pos, 0.44)) @ Matrix.Diagonal((1.80, 0.052, 0.024, 1.0)))
    # 6 dubových latí opěradla (skloněných o 15 stupňů dozadu)
    for i in range(6):
        z_pos = 0.54 + i * 0.068
        y_pos = 0.19 + (i * 0.018)
        m_back = Matrix.Translation((0, y_pos, z_pos)) @ Matrix.Rotation(math.radians(-14), 4, 'X') @ Matrix.Diagonal((1.80, 0.024, 0.052, 1.0))
        bmesh.ops.create_cube(bm, size=1.0, matrix=m_back)
    # 2 litinové bočnice s područkami a nohami
    for sx in (-0.82, 0.82):
        for sy in (-0.16, 0.18):
            res_leg = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, sy, 0.22)) @ Matrix.Diagonal((0.045, 0.055, 0.44, 1.0)))
            for v in res_leg['verts']:
                for f in v.link_faces: f.material_index = 1
        res_arm = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, 0.02, 0.62)) @ Matrix.Diagonal((0.045, 0.42, 0.035, 1.0)))
        for v in res_arm['verts']:
            for f in v.link_faces: f.material_index = 1

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(bnc_mesh)
    bm.free()

    # --------------------------------------------------------------------------
    # 5. DETAILNÍ PARKOVÁ LAMPA (Litinový sloup 3.6 m + lucerna s teplým světlem)
    # --------------------------------------------------------------------------
    lmp_mesh = bpy.data.meshes.new("Mesh_Park_StreetLamp")
    lmp_obj = bpy.data.objects.new("Park_StreetLamp_Lantern", lmp_mesh)
    col.objects.link(lmp_obj)
    lmp_obj.data.materials.append(mats["CastIron"])
    lmp_obj.data.materials.append(mats["LampGlass"])

    bm = bmesh.new()
    # Profilovaný litinový podstavec a sloup
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.18, radius2=0.11, depth=0.65, matrix=Matrix.Translation((0, 0, 0.325)))
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.065, radius2=0.045, depth=2.65, matrix=Matrix.Translation((0, 0, 1.95)))
    # Skleněná šestiboká lucerna nahoře (ve výšce 3.45 m)
    res_gl = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.14, radius2=0.22, depth=0.38, matrix=Matrix.Translation((0, 0, 3.45)))
    for v in res_gl['verts']:
        for f in v.link_faces: f.material_index = 1
    # Horní stříška lucerny
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.26, radius2=0.02, depth=0.16, matrix=Matrix.Translation((0, 0, 3.72)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(lmp_mesh)
    bm.free()

    # --------------------------------------------------------------------------
    # 6. KOSTKOVANÁ KAMENNÁ CESTA (s 3D obrubníky) A PŘÍRODNÍ HLINĚNÁ STEZKA
    # --------------------------------------------------------------------------
    # A) Dlážděná cesta z žulových kostek (šířka 2.8 m, délka 20 m + kamenné obrubníky)
    cob_mesh = bpy.data.meshes.new("Mesh_Path_Cobblestone")
    cob_obj = bpy.data.objects.new("Park_Path_Cobblestone_Segment", cob_mesh)
    col.objects.link(cob_obj)
    cob_obj.data.materials.append(mats["Cobblestone"])
    cob_obj.data.materials.append(mats["Stone"])

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.015)) @ Matrix.Diagonal((2.60, 20.0, 0.03, 1.0)))
    # Levý a pravý žulový obrubník (Curb)
    for sx in (-1.38, 1.38):
        res_curb = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, 0, 0.04)) @ Matrix.Diagonal((0.16, 20.0, 0.08, 1.0)))
        for v in res_curb['verts']:
            for f in v.link_faces: f.material_index = 1
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=6, use_grid_fill=True)
    for v in bm.verts:
        if abs(v.co.x) <= 1.32 and v.co.z > 0.02:
            v.co.z += 0.008 * math.cos((v.co.x / 1.32) * math.pi * 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(cob_mesh)
    bm.free()
    for p in cob_mesh.polygons:
        p.use_smooth = True

    # B) Hliněná běžecká stezka v parku (šířka 2.2 m, mírně zvlněná)
    drt_mesh = bpy.data.meshes.new("Mesh_Path_DirtTrail")
    drt_obj = bpy.data.objects.new("Park_Path_DirtTrail_Segment", drt_mesh)
    col.objects.link(drt_obj)
    drt_obj.data.materials.append(mats["DirtPath"])

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((4.5, 0, 0.01)) @ Matrix.Diagonal((2.20, 20.0, 0.02, 1.0)))
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=6, use_grid_fill=True)
    for v in bm.verts:
        dx = v.co.x - 4.5
        if v.co.z > 0.015:
            v.co.z += 0.008 * math.cos(min(1.0, abs(dx) / 1.10) * math.pi * 0.5) + math.sin(v.co.y * 0.7) * 0.003
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(drt_mesh)
    bm.free()
    for p in drt_mesh.polygons:
        p.use_smooth = True

    print("Všechny objekty (Horká láva, Zasněžené hory, Fontána, Lavičky, Lampy, Kamenné a Hliněné cesty) jsou vymodelovány!")
    return [lava_obj, mnt_obj, fnt_obj, bnc_obj, lmp_obj, cob_obj, drt_obj]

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

def main():
    objs = build_lab_mountains_and_park_props()
    models_dir = "/Users/pavelnovosad/Desktop/Test/unity/Assets/Resources/Models"

    # Export collection master FBX
    export_fbx(objs, os.path.join(models_dir, "Lab_Mountains_And_Park_Props.fbx"))

    # Export individual modular FBXs
    for o in objs:
        fbx_path = os.path.join(models_dir, f"{o.name}.fbx")
        export_fbx([o], fbx_path)

    print("Všechny FBX soubory úspěšně exportovány do Unity!")

if __name__ == "__main__":
    main()
