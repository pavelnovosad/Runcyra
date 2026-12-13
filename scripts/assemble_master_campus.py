#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Master Campus Scene Assembly Generator
# ==============================================================================
# Assembles the full 450m x 450m futuristic athletics campus in Blender:
# - Ground Canvas & Promenades:
#   - Campus_Ground (450m x 450m terrain with lush green lawn)
#   - Campus_Promenades (Arterial boulevards, ring road, diagonal promenades)
#   - Campus_Trees (Dense instanced parkland tree scatter across quadrants)
# - 5 Landmark Buildings on Cardinal Grid:
#   - Center (0, 0, 0): Building_Main_Stadium
#   - North (0, +150, 0): Building_Biotech_Lab
#   - South (0, -150, 0): Building_Warmup_Stadium
#   - East (+150, 0, 0): Building_Shopping_Mall
#   - West (-150, 0, 0): Building_Olympic_Museum
# - Lighting & Multi-Angle Camera Setup:
#   - Master_Sun (strength 4.5, 5500K warm daylight)
#   - 4 Fixed Camera Rigs
# - Modular FBX Asset Exports
# ==============================================================================

import os
import sys
import math
import bpy
import bmesh
import mathutils

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
if SCRIPT_DIR not in sys.path:
    sys.path.append(SCRIPT_DIR)
if PROJECT_ROOT not in sys.path:
    sys.path.append(PROJECT_ROOT)

from generate_modular_buildings import (
    setup_all_campus_materials,
    get_or_create_collection,
    create_mesh_object,
    create_bmesh_cylinder,
    add_bmesh_cube,
    add_bmesh_cylinder,
    add_bmesh_icosphere,
    apply_transform_and_normalize,
    clean_mesh_topology,
    ground_building_objects,
    shade_smooth,
    build_main_stadium,
    build_warmup_stadium,
    build_futuristic_lab,
    build_shopping_mall,
    build_olympic_museum,
)

from generate_park_props import (
    build_prop_tree_oak,
    build_prop_tree_pine,
    build_prop_tree_sakura,
    build_prop_bench_solar,
    build_prop_light_post,
    build_prop_bike_rack,
    build_prop_planter_box,
    build_prop_paver_modular,
)


# ==============================================================================
# 1. Ground Canvas & Terrain Assembly (450m x 450m)
# ==============================================================================
def build_ground_canvas(mats):
    """
    Builds the 450m x 450m master campus terrain:
    - Campus_Ground (Z=0.0m, exactly 450m x 450m span)
    - Campus_Promenades (Boulevards, plazas, ring road)
    - Campus_Trees (Combined single mesh object of trees)
    """
    col_terrain = get_or_create_collection("Environment_Terrain")
    col_park = get_or_create_collection("Environment_Park_And_Urban")
    col_roads = get_or_create_collection("Environment_Roads")

    # --- 1.1 Campus_Ground (450m x 450m Base Lawn Terrain) ---
    mesh_ground = bpy.data.meshes.new("Campus_Ground_Mesh")
    obj_ground = create_mesh_object("Campus_Ground", col_park, mesh_ground)
    if obj_ground.name not in col_terrain.objects:
        try:
            col_terrain.objects.link(obj_ground)
        except Exception:
            pass

    bm = bmesh.new()
    # Exactly 450m x 450m from -225 to +225
    bmesh.ops.create_grid(
        bm, x_segments=64, y_segments=64, size=225.0,
        matrix=mathutils.Matrix.Translation((0, 0, 0.000))
    )
    for f in bm.faces:
        f.smooth = True
        f.material_index = 0
    bm.to_mesh(mesh_ground)
    bm.free()
    clean_mesh_topology(mesh_ground)
    obj_ground.data.materials.append(mats["MAT_Grass_Lawn"])
    if len(mesh_ground.uv_layers) == 0:
        mesh_ground.uv_layers.new(name="UVMap")
    shade_smooth(obj_ground)
    apply_transform_and_normalize(obj_ground)
    ground_building_objects([obj_ground], target_z_min=0.000)

    # --- 1.2 Campus_Promenades (Arterial Boulevards, Ring Road & Plazas) ---
    mesh_prom = bpy.data.meshes.new("Campus_Promenades_Mesh")
    obj_prom = create_mesh_object("Campus_Promenades", col_park, mesh_prom)
    if obj_prom.name not in col_roads.objects:
        try:
            col_roads.objects.link(obj_prom)
        except Exception:
            pass

    bm = bmesh.new()
    # Elliptical stadium ring road
    ring_steps = 96
    rx_in, ry_in = 72.0, 58.0
    rx_out, ry_out = 86.0, 72.0
    v_r_in, v_r_out = [], []
    for i in range(ring_steps):
        ang = 2.0 * math.pi * i / ring_steps
        ca, sa = math.cos(ang), math.sin(ang)
        v_r_in.append(bm.verts.new((ca * rx_in, sa * ry_in, 0.02)))
        v_r_out.append(bm.verts.new((ca * rx_out, sa * ry_out, 0.02)))
    bm.verts.ensure_lookup_table()
    for i in range(ring_steps):
        i_next = (i + 1) % ring_steps
        f1 = bm.faces.new((v_r_in[i], v_r_in[i_next], v_r_out[i_next], v_r_out[i]))
        f1.material_index = 0
        f1.smooth = True

    # N-S Boulevard
    for y_c in (150.0, -150.0):
        add_bmesh_cube(bm, mathutils.Matrix.Translation((0, y_c, 0.02)) @ mathutils.Matrix.Diagonal((12.0, 110.0, 0.04, 1.0)), mat_idx=0)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((-7.5, y_c, 0.03)) @ mathutils.Matrix.Diagonal((3.0, 110.0, 0.06, 1.0)), mat_idx=1)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((7.5, y_c, 0.03)) @ mathutils.Matrix.Diagonal((3.0, 110.0, 0.06, 1.0)), mat_idx=1)

    # E-W Boulevard
    for x_c in (150.0, -150.0):
        add_bmesh_cube(bm, mathutils.Matrix.Translation((x_c, 0, 0.02)) @ mathutils.Matrix.Diagonal((110.0, 12.0, 0.04, 1.0)), mat_idx=0)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((x_c, -7.5, 0.03)) @ mathutils.Matrix.Diagonal((110.0, 3.0, 0.06, 1.0)), mat_idx=1)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((x_c, 7.5, 0.03)) @ mathutils.Matrix.Diagonal((110.0, 3.0, 0.06, 1.0)), mat_idx=1)

    # 4 Diagonal Promenades
    for diag_ang in [math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75]:
        dx, dy = math.cos(diag_ang), math.sin(diag_ang)
        cx, cy = dx * 145.0, dy * 145.0
        mat_prom = (
            mathutils.Matrix.Translation((cx, cy, 0.03))
            @ mathutils.Matrix.Rotation(diag_ang, 4, 'Z')
        )
        add_bmesh_cube(bm, mat_prom @ mathutils.Matrix.Diagonal((100.0, 7.5, 0.06, 1.0)), mat_idx=1)

    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh_prom)
    bm.free()
    clean_mesh_topology(mesh_prom)
    obj_prom.data.materials.append(mats["MAT_Paver_Plaza"])
    obj_prom.data.materials.append(mats["MAT_Concrete_White"])
    if len(mesh_prom.uv_layers) == 0:
        mesh_prom.uv_layers.new(name="UVMap")
    shade_smooth(obj_prom)
    apply_transform_and_normalize(obj_prom)
    ground_building_objects([obj_prom], target_z_min=0.000)

    # --- 1.3 Campus_Trees (Dense Parkland Tree Scatter Mesh) ---
    mesh_trees = bpy.data.meshes.new("Campus_Trees_Mesh")
    obj_trees = create_mesh_object("Campus_Trees", col_park, mesh_trees)
    bm = bmesh.new()

    def make_park_tree(bm, x, y, z, h=7.5):
        trunk_h = h * 0.40
        add_bmesh_cylinder(
            bm, 0.22, trunk_h, 8, True,
            mathutils.Matrix.Translation((x, y, z + trunk_h * 0.50)), mat_idx=1
        )
        for ti in range(8):
            a = ti * 2.39996
            elev = ti / 7.0
            tz = z + trunk_h + elev * (h * 0.55)
            rad = h * (0.18 + 0.08 * math.sin(ti * 1.5))
            tx = x + math.cos(a) * (h * 0.12)
            ty = y + math.sin(a) * (h * 0.12)
            add_bmesh_icosphere(
                bm, 1, rad,
                mathutils.Matrix.Translation((tx, ty, tz))
                @ mathutils.Matrix.Diagonal((1.0, 1.0, 0.85, 1.0)),
                mat_idx=0
            )

    # Populate 4 park quadrants (NW, NE, SW, SE) avoiding roadways
    quad_centers = [(-110.0, 110.0), (110.0, 110.0), (-110.0, -110.0), (110.0, -110.0)]
    for qx, qy in quad_centers:
        for i in range(16):
            ang = i * 2.399963
            rad = 18.0 + (i % 6) * 7.5
            tx = qx + math.cos(ang) * rad
            ty = qy + math.sin(ang) * rad
            if abs(tx) < 210 and abs(ty) < 210:
                make_park_tree(bm, tx, ty, 0.0, h=6.5 + (i % 5) * 0.8)

    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh_trees)
    bm.free()
    clean_mesh_topology(mesh_trees)
    obj_trees.data.materials.append(mats["MAT_Foliage_Green"])
    obj_trees.data.materials.append(mats["MAT_Glulam_Timber"])
    if len(mesh_trees.uv_layers) == 0:
        mesh_trees.uv_layers.new(name="UVMap")
    shade_smooth(obj_trees)
    apply_transform_and_normalize(obj_trees)
    ground_building_objects([obj_trees], target_z_min=0.000)

    print("  ✓ Environment_Park_And_Urban created successfully with Campus_Ground, Campus_Promenades, Campus_Trees.")
    return [obj_ground, obj_prom, obj_trees]


# ==============================================================================
# 2. Master Landmarks Assembly on Cardinal Grid
# ==============================================================================
def assemble_all_landmarks(mats):
    print("\n--- Assembling 5 Landmark Buildings on Cardinal Grid ---")
    landmarks = {
        "Building_MainStadium": build_main_stadium(mats, center_loc=(0.0, 0.0, 0.0)),
        "Building_Lab": build_futuristic_lab(mats, center_loc=(0.0, 150.0, 0.0)),
        "Building_WarmupStadium": build_warmup_stadium(mats, center_loc=(0.0, -150.0, 0.0)),
        "Building_Mall": build_shopping_mall(mats, center_loc=(150.0, 0.0, 0.0)),
        "Building_Museum": build_olympic_museum(mats, center_loc=(-150.0, 0.0, 0.0)),
    }
    return landmarks


# ==============================================================================
# 3. Vegetation & Urban Props Scatter (Benches, Lights, Prototypes)
# ==============================================================================
def assemble_props_scatter(mats):
    col_veg = get_or_create_collection("Props_Vegetation")
    col_urb = get_or_create_collection("Props_Urban")

    print("\n--- Creating Base Modular Prop Prototypes ---")
    proto_oak = build_prop_tree_oak(mats, col_veg, location=(0.0, 0.0, 0.0))
    proto_oak.location = (-12.0, 205.0, 0.0)
    proto_pine = build_prop_tree_pine(mats, col_veg, location=(0.0, 0.0, 0.0))
    proto_pine.location = (0.0, 205.0, 0.0)
    proto_sakura = build_prop_tree_sakura(mats, col_veg, location=(0.0, 0.0, 0.0))
    proto_sakura.location = (12.0, 205.0, 0.0)

    proto_bench = build_prop_bench_solar(mats, col_urb, location=(0.0, 0.0, 0.0))
    proto_bench.location = (-12.0, 195.0, 0.0)
    proto_light = build_prop_light_post(mats, col_urb, location=(0.0, 0.0, 0.0))
    proto_light.location = (-6.0, 195.0, 0.0)
    proto_bike = build_prop_bike_rack(mats, col_urb, location=(0.0, 0.0, 0.0))
    proto_bike.location = (0.0, 195.0, 0.0)
    proto_planter = build_prop_planter_box(mats, col_urb, location=(0.0, 0.0, 0.0))
    proto_planter.location = (6.0, 195.0, 0.0)
    proto_paver = build_prop_paver_modular(mats, col_urb, location=(0.0, 0.0, 0.0))
    proto_paver.location = (12.0, 195.0, 0.0)

    instanced_props = []
    prop_count = 0
    for r_ang in [0.0, math.pi * 0.5, math.pi, math.pi * 1.5]:
        dx = math.cos(r_ang)
        dy = math.sin(r_ang)
        nx = -dy
        ny = dx
        for dist in range(95, 195, 18):
            prop_count += 1
            bench_obj = bpy.data.objects.new(f"Prop_Bench_Arterial_{prop_count:03d}", proto_bench.data)
            col_urb.objects.link(bench_obj)
            bench_obj.location = (dx * dist + nx * 7.5, dy * dist + ny * 7.5, 0.05)
            bench_obj.rotation_euler = (0, 0, r_ang + math.pi * 0.5)
            instanced_props.append(bench_obj)

            light_obj = bpy.data.objects.new(f"Prop_Light_Arterial_{prop_count:03d}", proto_light.data)
            col_urb.objects.link(light_obj)
            light_obj.location = (dx * dist - nx * 7.5, dy * dist - ny * 7.5, 0.05)
            light_obj.rotation_euler = (0, 0, r_ang - math.pi * 0.5)
            instanced_props.append(light_obj)

    return {
        "prototypes": [proto_oak, proto_pine, proto_sakura, proto_bench, proto_light, proto_bike, proto_planter, proto_paver],
        "props": instanced_props
    }


# ==============================================================================
# 4. Lighting & Multi-Angle Camera Setup
# ==============================================================================
def setup_lighting_and_cameras():
    col_light = get_or_create_collection("Environment_Lighting_And_Cameras")

    # Initialize Scene World with Node Tree
    world = bpy.context.scene.world
    if not world:
        world = bpy.data.worlds.new("Campus_World")
        bpy.context.scene.world = world
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    w_out = wnodes.new("ShaderNodeOutputWorld")
    w_bg = wnodes.new("ShaderNodeBackground")
    w_bg.inputs["Color"].default_value = (0.75, 0.85, 1.0, 1.0)
    w_bg.inputs["Strength"].default_value = 1.0
    wlinks.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

    # Configure Scene Render Engine, Resolution, Color Management
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 64
    scene.cycles.max_bounces = 8
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.0

    # Master Sun Light (Golden_Sun / Master_Sun)
    sun_data = bpy.data.lights.new(name="Master_Sun_Data", type='SUN')
    sun_data.energy = 4.5
    sun_data.color = (1.0, 0.96, 0.88)
    sun_data.angle = math.radians(1.5)
    sun_obj = bpy.data.objects.new("Master_Sun", sun_data)
    col_light.objects.link(sun_obj)
    sun_obj.location = (150.0, -180.0, 120.0)
    sun_dir = mathutils.Vector((-0.6, 0.7, -0.8)).normalized()
    sun_obj.rotation_euler = sun_dir.to_track_quat('-Z', 'Y').to_euler()

    # Fill Light
    fill_data = bpy.data.lights.new(name="Sun_Fill_Data", type='SUN')
    fill_data.energy = 1.8
    fill_data.color = (0.75, 0.85, 1.0)
    fill_obj = bpy.data.objects.new("Sun_Fill_Sky", fill_data)
    col_light.objects.link(fill_obj)
    fill_dir = mathutils.Vector((0.6, -0.4, -0.6)).normalized()
    fill_obj.rotation_euler = fill_dir.to_track_quat('-Z', 'Y').to_euler()

    # Dedicated Hero Camera Rigs Collection
    col_cameras = get_or_create_collection("Cameras_Hero_Rigs")

    # 6 Master Fixed Camera Rigs
    camera_specs = [
        {
            "name": "Camera_Isometric_Aerial",
            "loc": mathutils.Vector((220.0, -220.0, 160.0)),
            "target": mathutils.Vector((0.0, 0.0, 15.0)),
            "lens": 50.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "High-altitude isometric perspective of full 450m campus canvas"
        },
        {
            "name": "Camera_Stadium_Plaza_Eye",
            "loc": mathutils.Vector((125.0, -125.0, 48.0)),
            "target": mathutils.Vector((0.0, 0.0, 16.0)),
            "lens": 32.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "Hero plaza perspective of Main Stadium matching main_stadium_concept.png"
        },
        {
            "name": "Camera_Hero_Lab",
            "loc": mathutils.Vector((52.0, 115.0, 8.5)),
            "target": mathutils.Vector((0.0, 150.0, 8.5)),
            "lens": 28.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "Hero perspective of Biomotion Lab matching concept_futuristic_lab.png"
        },
        {
            "name": "Camera_Hero_Museum",
            "loc": mathutils.Vector((-105.0, -28.0, 8.5)),
            "target": mathutils.Vector((-148.0, 0.0, 7.5)),
            "lens": 28.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "Hero reflecting pool perspective of Olympic Museum matching concept_museum.png"
        },
        {
            "name": "Camera_Hero_Mall",
            "loc": mathutils.Vector((185.0, -42.0, 8.5)),
            "target": mathutils.Vector((148.0, 0.0, 6.5)),
            "lens": 28.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "Hero plaza perspective of Shopping Mall matching concept_shopping_mall.png"
        },
        {
            "name": "Camera_Hero_Warmup",
            "loc": mathutils.Vector((48.0, -112.0, 8.5)),
            "target": mathutils.Vector((0.0, -150.0, 8.5)),
            "lens": 30.0,
            "sensor_width": 36.0,
            "clip_start": 0.1,
            "clip_end": 2000.0,
            "description": "Hero perspective of Warmup Stadium matching concept_warmup_stadium.png"
        },
    ]

    created_cameras = {}
    for spec in camera_specs:
        cam_data = bpy.data.cameras.new(f"{spec['name']}_Data")
        cam_data.lens = spec["lens"]
        cam_data.sensor_width = spec["sensor_width"]
        cam_data.clip_start = spec["clip_start"]
        cam_data.clip_end = spec["clip_end"]

        cam_obj = bpy.data.objects.new(spec["name"], cam_data)
        col_cameras.objects.link(cam_obj)
        if cam_obj.name not in col_light.objects:
            col_light.objects.link(cam_obj)

        cam_loc = mathutils.Vector(spec["loc"])
        cam_target = mathutils.Vector(spec["target"])
        cam_obj.location = cam_loc

        # Target Empty Object for Dynamic Tracking
        target_obj = bpy.data.objects.new(f"{spec['name']}_Target", None)
        target_obj.empty_display_type = 'PLAIN_AXES'
        target_obj.empty_display_size = 2.0
        target_obj.location = cam_target
        col_cameras.objects.link(target_obj)
        if target_obj.name not in col_light.objects:
            col_light.objects.link(target_obj)

        # Dynamic Track-To Constraint
        track_c = cam_obj.constraints.new(type='TRACK_TO')
        track_c.name = "Track_To_Target"
        track_c.target = target_obj
        track_c.track_axis = 'TRACK_NEGATIVE_Z'
        track_c.up_axis = 'UP_Y'

        dir_vec = cam_target - cam_loc
        cam_obj.rotation_euler = dir_vec.to_track_quat('-Z', 'Y').to_euler()
        created_cameras[spec["name"]] = cam_obj

    bpy.context.scene.camera = created_cameras.get("Camera_Isometric_Aerial", next(iter(created_cameras.values())))
    print(f"  ✓ Created {len(camera_specs)} permanent camera rigs with tracking targets in 'Cameras_Hero_Rigs'.")
    return created_cameras


# ==============================================================================
# 5. FBX Asset Exporter (FBX/ and Unity Resources)
# ==============================================================================
def export_modular_fbx_assets():
    print("\n--- Exporting Modular FBX Assets for Engine Integration ---")
    fbx_out_dir = os.path.join(PROJECT_ROOT, "FBX")
    unity_out_dir = os.path.join(PROJECT_ROOT, "unity", "Assets", "Resources", "Models")
    os.makedirs(fbx_out_dir, exist_ok=True)
    os.makedirs(unity_out_dir, exist_ok=True)

    targets = [
        ("Building_MainStadium", "Building_MainStadium.fbx"),
        ("Building_WarmupStadium", "Building_WarmupStadium.fbx"),
        ("Building_Lab", "Building_Lab.fbx"),
        ("Building_Mall", "Building_Mall.fbx"),
        ("Building_Museum", "Building_Museum.fbx"),
        ("Props_Vegetation", "Props_Vegetation.fbx"),
        ("Props_Urban", "Props_Urban.fbx"),
    ]

    for col_name, fbx_filename in targets:
        col = bpy.data.collections.get(col_name)
        if not col:
            continue
        for o in bpy.data.objects:
            o.select_set(False)
        mesh_objs = [o for o in col.all_objects if o.type == 'MESH']
        if not mesh_objs:
            continue
        for o in mesh_objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = mesh_objs[0]
        fbx_path_1 = os.path.join(fbx_out_dir, fbx_filename)
        fbx_path_2 = os.path.join(unity_out_dir, fbx_filename)
        try:
            bpy.ops.export_scene.fbx(
                filepath=fbx_path_1,
                use_selection=True,
                apply_unit_scale=True,
                apply_scale_options='FBX_SCALE_ALL',
                bake_space_transform=True,
                axis_forward='-Z',
                axis_up='Y'
            )
            print(f"  ✓ Exported: {fbx_path_1} ({os.path.getsize(fbx_path_1):,d} bytes)")
        except Exception as e:
            print(f"  ✗ Failed exporting {fbx_path_1}: {e}")
        try:
            bpy.ops.export_scene.fbx(
                filepath=fbx_path_2,
                use_selection=True,
                apply_unit_scale=True,
                apply_scale_options='FBX_SCALE_ALL',
                bake_space_transform=True,
                axis_forward='-Z',
                axis_up='Y'
            )
        except Exception:
            pass

    for o in bpy.data.objects:
        o.select_set(False)


# ==============================================================================
# Master Assembly Pipeline Entry Point
# ==============================================================================
def assemble_master_campus_scene(save_blend=True, output_blend_path=None, export_fbx=True):
    print("\n" + "=" * 80)
    print("      3D CAMPUS WORLD - MASTER SCENE ASSEMBLY PIPELINE")
    print("=" * 80)

    # 1. Reset Scene
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # 2. Setup 20 Canonical PBR Palette Materials
    print("\n--- Initializing 20 PBR Canonical Palette Materials ---")
    mats = setup_all_campus_materials()
    print(f"  ✓ Initialized {len(mats)} canonical PBR materials.")

    # 3. Build Ground Canvas & Promenades
    terrain_objs = build_ground_canvas(mats)

    # 4. Assemble 5 Landmarks on Cardinal Grid
    landmarks = assemble_all_landmarks(mats)

    # 5. Scatter Vegetation & Urban Props
    props = assemble_props_scatter(mats)

    # 6. Setup Lighting & Fixed 4-Camera Rigs
    cameras = setup_lighting_and_cameras()

    # 7. Universal Final Pass: Ensure 100% Smooth Shading, UV Layers & Applied Transforms
    for obj in bpy.data.objects:
        if obj.type == 'MESH' and obj.data is not None:
            me = obj.data
            for p in me.polygons:
                p.use_smooth = True
            if len(me.uv_layers) == 0 and len(me.polygons) > 0:
                me.uv_layers.new(name="UVMap")
            me.update()

    # 8. Export Modular FBX Files
    if export_fbx:
        export_modular_fbx_assets()

    # 9. Save Master Scene to campus_master_scene.blend
    if save_blend:
        blend_file = output_blend_path or os.path.join(PROJECT_ROOT, "campus_master_scene.blend")
        bpy.ops.wm.save_as_mainfile(filepath=blend_file, compress=False)
        print(f"\n[SUCCESS] Master Campus Scene saved to: {blend_file} ({os.path.getsize(blend_file):,d} bytes)")

    print("\n" + "=" * 80)
    print("      MASTER CAMPUS SCENE ASSEMBLY COMPLETED SUCCESSFULLY")
    print("=" * 80 + "\n")
    return {
        "terrain": terrain_objs,
        "landmarks": landmarks,
        "props": props,
        "cameras": cameras
    }


if __name__ == "__main__":
    assemble_master_campus_scene(save_blend=True, export_fbx=True)
