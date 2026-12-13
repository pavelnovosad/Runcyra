import bpy
import bmesh
import math
import os
import sys
from mathutils import Matrix

# ==============================================================================
# 1. TOP FOTOREALISTICKÉ PROCEDURÁLNÍ MATERIÁLY STADIONU (Tartan, Trávník, Písek, Beton)
# ==============================================================================
def create_stadium_pro_materials():
    mats = {}

    # --------------------------------------------------------------------------
    # A) MONDO SUPER-X TARTAN (Porézní EPDM pryžový granulát s mikro-odlesky)
    # --------------------------------------------------------------------------
    mat_tartan = bpy.data.materials.new(name="MAT_Stadium_MondoTartan_Pro")
    mat_tartan.use_nodes = True
    nodes = mat_tartan.node_tree.nodes
    links = mat_tartan.node_tree.links
    bsdf = nodes.get("Principled BSDF")

    tex_coord = nodes.new("ShaderNodeTexCoord")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (350.0, 350.0, 350.0) # Jemná zrnitost gumového granulátu

    voronoi = nodes.new("ShaderNodeTexVoronoi")
    voronoi.feature = 'F1'
    voronoi.inputs["Scale"].default_value = 12.0

    noise_wear = nodes.new("ShaderNodeTexNoise")
    noise_wear.inputs["Scale"].default_value = 4.5
    noise_wear.inputs["Detail"].default_value = 8.0

    ramp_col = nodes.new("ShaderNodeValToRGB")
    ramp_col.color_ramp.elements[0].position = 0.25
    ramp_col.color_ramp.elements[0].color = (0.52, 0.09, 0.06, 1.0) # Tmavší póry mezi zrny tartanu
    ramp_col.color_ramp.elements[1].position = 0.75
    ramp_col.color_ramp.elements[1].color = (0.76, 0.16, 0.11, 1.0) # Svrchní cihlově červený EPDM granulát

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.42
    bump.inputs["Distance"].default_value = 0.003

    bsdf.inputs["Roughness"].default_value = 0.68

    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], voronoi.inputs["Vector"])
    links.new(voronoi.outputs["Distance"], ramp_col.inputs["Fac"])
    links.new(ramp_col.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(voronoi.outputs["Distance"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    mats["Tartan"] = mat_tartan

    # --------------------------------------------------------------------------
    # B) STADIONOVÝ TRÁVNÍK S PRUHY OD SEKAČKY (Infield Mowed Stripes Turf)
    # --------------------------------------------------------------------------
    mat_grass = bpy.data.materials.new(name="MAT_Stadium_InfieldTurf_Striped")
    mat_grass.use_nodes = True
    n_g = mat_grass.node_tree.nodes
    l_g = mat_grass.node_tree.links
    bsdf_g = n_g.get("Principled BSDF")

    tc_g = n_g.new("ShaderNodeTexCoord")
    wave = n_g.new("ShaderNodeTexWave")
    wave.wave_type = 'BANDS'
    wave.bands_direction = 'X'
    wave.inputs["Scale"].default_value = 18.0 # Pruhy posekané trávy každých 5 metrů
    wave.inputs["Distortion"].default_value = 0.3

    ramp_g = n_g.new("ShaderNodeValToRGB")
    ramp_g.color_ramp.elements[0].position = 0.45
    ramp_g.color_ramp.elements[0].color = (0.07, 0.28, 0.05, 1.0) # Tmavší pás (stébla ohnutá k divákovi)
    ramp_g.color_ramp.elements[1].position = 0.55
    ramp_g.color_ramp.elements[1].color = (0.13, 0.40, 0.07, 1.0) # Světlejší pás (stébla ohnutá od diváka)

    noise_blade = n_g.new("ShaderNodeTexNoise")
    noise_blade.inputs["Scale"].default_value = 600.0
    noise_blade.inputs["Detail"].default_value = 12.0

    bump_g = n_g.new("ShaderNodeBump")
    bump_g.inputs["Strength"].default_value = 0.35

    bsdf_g.inputs["Roughness"].default_value = 0.58
    l_g.new(tc_g.outputs["Generated"], wave.inputs["Vector"])
    l_g.new(wave.outputs["Fac"], ramp_g.inputs["Fac"])
    l_g.new(ramp_g.outputs["Color"], bsdf_g.inputs["Base Color"])
    l_g.new(noise_blade.outputs["Fac"], bump_g.inputs["Height"])
    l_g.new(bump_g.outputs["Normal"], bsdf_g.inputs["Normal"])
    mats["Turf"] = mat_grass

    # --------------------------------------------------------------------------
    # C) VLHKÝ KŘEMIČITÝ PÍSEK V DOSKOČIŠTI (S uhrabanými drážkami a třpytem zrn)
    # --------------------------------------------------------------------------
    mat_sand = bpy.data.materials.new(name="MAT_Stadium_LongJumpSand_Raked")
    mat_sand.use_nodes = True
    n_s = mat_sand.node_tree.nodes
    l_s = mat_sand.node_tree.links
    bsdf_s = n_s.get("Principled BSDF")

    bsdf_s.inputs["Base Color"].default_value = (0.82, 0.71, 0.50, 1.0)
    bsdf_s.inputs["Roughness"].default_value = 0.62

    wave_rake = n_s.new("ShaderNodeTexWave")
    wave_rake.inputs["Scale"].default_value = 120.0 # Jemné podélné brázdy od uhrabání pískoviště
    noise_grains = n_s.new("ShaderNodeTexNoise")
    noise_grains.inputs["Scale"].default_value = 1200.0

    bump_s = n_s.new("ShaderNodeBump")
    bump_s.inputs["Strength"].default_value = 0.30
    l_s.new(wave_rake.outputs["Fac"], bump_s.inputs["Height"])
    l_s.new(bump_s.outputs["Normal"], bsdf_s.inputs["Normal"])
    mats["Sand"] = mat_sand

    # --------------------------------------------------------------------------
    # D) KARTÁČOVANÝ BETON VRHACÍHO KRUHU (Se stopami magnézia a šmouhami od bot)
    # --------------------------------------------------------------------------
    mat_circle = bpy.data.materials.new(name="MAT_Stadium_ThrowingCircle_Concrete")
    mat_circle.use_nodes = True
    n_c = mat_circle.node_tree.nodes
    l_c = mat_circle.node_tree.links
    bsdf_c = n_c.get("Principled BSDF")

    noise_c = n_c.new("ShaderNodeTexNoise")
    noise_c.inputs["Scale"].default_value = 18.0
    noise_c.inputs["Detail"].default_value = 15.0

    ramp_c = n_c.new("ShaderNodeValToRGB")
    ramp_c.color_ramp.elements[0].position = 0.35
    ramp_c.color_ramp.elements[0].color = (0.48, 0.49, 0.51, 1.0) # Beton
    ramp_c.color_ramp.elements[1].position = 0.78
    ramp_c.color_ramp.elements[1].color = (0.78, 0.79, 0.81, 1.0) # Bílé stopy magnézia ve vrhacím kruhu

    bsdf_c.inputs["Roughness"].default_value = 0.78
    l_c.new(noise_c.outputs["Fac"], ramp_c.inputs["Fac"])
    l_c.new(ramp_c.outputs["Color"], bsdf_c.inputs["Base Color"])
    mats["ConcreteCircle"] = mat_circle

    return mats

# ==============================================================================
# 2. 3D MODEL DIVÁKA PRO GPU INSTANCING V UNITY (50 000 lidí bez zátěže CPU)
# ==============================================================================
def create_gpu_instanced_spectator():
    """
    Vytvoří optimalizovaný 3D model diváka (~220 polygonů), který má ve Vertex Colors:
    - Red (R) = Maska trička/bundy (v Unity dostane každý divák jinou barvu dresu/vlajky)
    - Green (G) = Váha zvedání rukou (pro animaci tleskání a mexické vlny přímo na GPU!)
    """
    mesh = bpy.data.meshes.new("Mesh_Spectator_GPU")
    obj = bpy.data.objects.new("Stadium_Spectator_GPU_Prefab", mesh)
    bpy.context.scene.collection.objects.link(obj)

    bm = bmesh.new()
    # Trup
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 1.15)) @ Matrix.Diagonal((0.44, 0.24, 0.62, 1.0)))
    # Hlava
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=8, radius=0.11, matrix=Matrix.Translation((0, 0, 1.62)))
    # Nohy
    for sx in (-0.12, 0.12):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, 0, 0.42)) @ Matrix.Diagonal((0.15, 0.16, 0.84, 1.0)))
    # Paže (mírně zvednuté pro jásání / tleskání)
    for sx in (-0.30, 0.30):
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx, -0.05, 1.32)) @ Matrix.Diagonal((0.12, 0.12, 0.58, 1.0)))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    # Zápis Vertex Color masky pro GPU Shader v Unity
    color_attr = mesh.color_attributes.new(name="Crowd_GPU_Mask", type='BYTE_COLOR', domain='CORNER')
    for poly in mesh.polygons:
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            is_shirt = 1.0 if (0.84 <= v.z <= 1.48) else 0.0
            is_arms_or_upper = 1.0 if (abs(v.x) > 0.22 or v.z > 1.35) else 0.0
            color_attr.data[loop_idx].color = (is_shirt, is_arms_or_upper, 0.0, 1.0)

    # Přidání výchozího materiálu
    mat_spec = bpy.data.materials.new(name="MAT_Spectator_Instanced")
    mat_spec.use_nodes = True
    obj.data.materials.append(mat_spec)

    print("Materiály stadionu a 3D divák pro GPU Instancing byly vytvořeny!")
    return obj

def export_spectator_fbx(spectator_obj, output_path):
    os.makedirs(os.path.dirname(os.path.abspath(output_path)), exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    spectator_obj.select_set(True)
    bpy.context.view_layer.objects.active = spectator_obj

    bpy.ops.export_scene.fbx(
        filepath=output_path,
        use_selection=True,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'MESH'},
        mesh_smooth_type='FACE'
    )
    print(f"Exported Spectator FBX to: {output_path} ({os.path.getsize(output_path):,d} bytes)")

def create_stadium_surfaces_preview_plane(mats, output_path):
    # Vytvoření ukázkového předváděcího meshe pro materiály stadionu
    col_name = "Stadium_Surfaces_Showcase"
    col = bpy.data.collections.new(col_name)
    bpy.context.scene.collection.children.link(col)

    surface_objs = []
    positions = [
        ("Surface_Tartan_Track", mats["Tartan"], (-6.0, 0, 0)),
        ("Surface_Infield_Turf", mats["Turf"], (-2.0, 0, 0)),
        ("Surface_LongJump_Sand", mats["Sand"], (2.0, 0, 0)),
        ("Surface_Throwing_Circle", mats["ConcreteCircle"], (6.0, 0, 0))
    ]

    for name, mat, pos in positions:
        mesh = bpy.data.meshes.new(f"Mesh_{name}")
        obj = bpy.data.objects.new(name, mesh)
        col.objects.link(obj)
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=16, y_segments=16, size=1.8, matrix=Matrix.Translation(pos))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        obj.data.materials.append(mat)
        surface_objs.append(obj)

    bpy.ops.object.select_all(action='DESELECT')
    for obj in surface_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = surface_objs[0]

    bpy.ops.export_scene.fbx(
        filepath=output_path,
        use_selection=True,
        apply_scale_options='FBX_SCALE_UNITS',
        axis_forward='-Z',
        axis_up='Y',
        use_space_transform=True,
        bake_space_transform=True,
        object_types={'MESH'},
        mesh_smooth_type='FACE'
    )
    print(f"Exported Stadium Surfaces FBX to: {output_path} ({os.path.getsize(output_path):,d} bytes)")

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0

    mats = create_stadium_pro_materials()
    spectator = create_gpu_instanced_spectator()

    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.abspath(os.path.join(script_dir, ".."))
    models_dir = os.path.join(project_root, "unity", "Assets", "Resources", "Models")

    spectator_fbx = os.path.join(models_dir, "Stadium_Spectator_GPU_Prefab.fbx")
    export_spectator_fbx(spectator, spectator_fbx)

    surfaces_fbx = os.path.join(models_dir, "Stadium_Surfaces_PBR.fbx")
    create_stadium_surfaces_preview_plane(mats, surfaces_fbx)

    print("ALL STADIUM SURFACES AND GPU SPECTATOR ASSETS EXPORTED SUCCESSFULLY!")
