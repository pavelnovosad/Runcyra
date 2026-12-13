# ==============================================================================
# RunCyra Master Stadium Builder for Blender
# Generates a photorealistic IAAF Diamond League 400m Stadium
# ==============================================================================

import bpy
import bmesh
import math

def build_runcyra_master_stadium():
    # 1. Clean existing scene
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)

    # 2. PBR Material Helper
    def create_pbr_material(name, color, roughness=0.5, metallic=0.0, specular=0.5, emissive_color=None, emissive_strength=0.0):
        mat = bpy.data.materials.new(name=name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs['Base Color'].default_value = color
            bsdf.inputs['Roughness'].default_value = roughness
            bsdf.inputs['Metallic'].default_value = metallic
            if 'Specular' in bsdf.inputs:
                bsdf.inputs['Specular'].default_value = specular
            if emissive_color and emissive_strength > 0:
                if 'Emission Color' in bsdf.inputs:
                    bsdf.inputs['Emission Color'].default_value = emissive_color
                    bsdf.inputs['Emission Strength'].default_value = emissive_strength
        return mat

    # Create Core Materials
    mat_tartan = create_pbr_material("Mat_TartanTrack", (0.62, 0.12, 0.06, 1.0), roughness=0.75, metallic=0.0)
    mat_lanes = create_pbr_material("Mat_LaneMarkings", (0.95, 0.95, 0.92, 1.0), roughness=0.4, metallic=0.0)
    mat_grass = create_pbr_material("Mat_GrassField", (0.12, 0.38, 0.10, 1.0), roughness=0.85, metallic=0.0)
    mat_sand = create_pbr_material("Mat_SandPit", (0.85, 0.76, 0.58, 1.0), roughness=0.9, metallic=0.0)
    mat_concrete = create_pbr_material("Mat_ConcreteStands", (0.25, 0.27, 0.30, 1.0), roughness=0.7, metallic=0.1)
    mat_steel = create_pbr_material("Mat_SteelStructure", (0.15, 0.16, 0.18, 1.0), roughness=0.35, metallic=0.85)
    mat_floodlight = create_pbr_material("Mat_FloodlightEmissive", (1.0, 0.95, 0.85, 1.0), roughness=0.1, emissive_color=(1.0, 0.95, 0.85, 1.0), emissive_strength=15.0)
    mat_led = create_pbr_material("Mat_LEDPerimeter", (0.05, 0.6, 1.0, 1.0), roughness=0.2, emissive_color=(0.05, 0.6, 1.0, 1.0), emissive_strength=4.0)

    # 3. Build IAAF 400m Track Surface
    mesh_track = bpy.data.meshes.new("Tartan_Track_Mesh")
    obj_track = bpy.data.objects.new("Tartan_Track", mesh_track)
    bpy.context.collection.objects.link(obj_track)

    bm = bmesh.new()
    R_inner = 36.5
    R_outer = 36.5 + (8 * 1.22) # 46.26m
    L_straight = 84.39
    cx_right = L_straight / 2.0
    cx_left = -L_straight / 2.0

    segments_per_curve = 64
    steps_straight = 32
    verts_inner, verts_outer = [], []

    # Top straight
    for i in range(steps_straight + 1):
        t = i / steps_straight
        x = cx_right - t * L_straight
        verts_inner.append((x, R_inner, 0.0))
        verts_outer.append((x, R_outer, 0.0))

    # Left curve
    for i in range(segments_per_curve + 1):
        t = i / segments_per_curve
        angle = math.pi / 2.0 + t * math.pi
        x = cx_left + R_inner * math.cos(angle)
        y = R_inner * math.sin(angle)
        x_out = cx_left + R_outer * math.cos(angle)
        y_out = R_outer * math.sin(angle)
        verts_inner.append((x, y, 0.0))
        verts_outer.append((x_out, y_out, 0.0))

    # Bottom straight
    for i in range(steps_straight + 1):
        t = i / steps_straight
        x = cx_left + t * L_straight
        verts_inner.append((x, -R_inner, 0.0))
        verts_outer.append((x, -R_outer, 0.0))

    # Right curve
    for i in range(segments_per_curve + 1):
        t = i / segments_per_curve
        angle = -math.pi / 2.0 + t * math.pi
        x = cx_right + R_inner * math.cos(angle)
        y = R_inner * math.sin(angle)
        x_out = cx_right + R_outer * math.cos(angle)
        y_out = R_outer * math.sin(angle)
        verts_inner.append((x, y, 0.0))
        verts_outer.append((x_out, y_out, 0.0))

    bm_verts_in = [bm.verts.new(v) for v in verts_inner]
    bm_verts_out = [bm.verts.new(v) for v in verts_outer]
    bm.verts.ensure_lookup_table()

    for i in range(len(verts_inner) - 1):
        bm.faces.new((bm_verts_in[i], bm_verts_out[i], bm_verts_out[i+1], bm_verts_in[i+1]))

    bm.to_mesh(mesh_track)
    bm.free()
    obj_track.data.materials.append(mat_tartan)

    # 4. Build Inner Grass Pitch
    bpy.ops.mesh.primitive_circle_add(vertices=128, radius=R_inner, fill_type='NGON', location=(cx_left, 0, 0))
    pitch_left = bpy.context.active_object
    bpy.ops.mesh.primitive_circle_add(vertices=128, radius=R_inner, fill_type='NGON', location=(cx_right, 0, 0))
    pitch_right = bpy.context.active_object
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, 0))
    pitch_mid = bpy.context.active_object
    pitch_mid.scale = (L_straight, R_inner * 2.0, 1.0)

    bpy.ops.object.select_all(action='DESELECT')
    pitch_left.select_set(True)
    pitch_right.select_set(True)
    pitch_mid.select_set(True)
    bpy.context.view_layer.objects.active = pitch_mid
    bpy.ops.object.join()
    pitch_full = bpy.context.active_object
    pitch_full.name = "Grass_Pitch_Master"
    pitch_full.data.materials.append(mat_grass)

    # 5. Build Long Jump Sand Pit
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, -28.0, 0.02))
    sand_pit = bpy.context.active_object
    sand_pit.name = "LongJump_SandPit"
    sand_pit.scale = (9.0, 3.0, 0.1)
    sand_pit.data.materials.append(mat_sand)

    # 6. Build Perimeter LED Ribbon & Seating Bowl Deck
    R_led = R_outer + 0.3
    mesh_led = bpy.data.meshes.new("LED_Ribbon_Mesh")
    obj_led = bpy.data.objects.new("LED_Perimeter_Ribbon", mesh_led)
    bpy.context.collection.objects.link(obj_led)
    bm_led = bmesh.new()

    v_bot, v_top = [], []
    for i in range(steps_straight + 1):
        t = i / steps_straight
        x = cx_right - t * L_straight
        v_bot.append((x, R_led, 0.0))
        v_top.append((x, R_led, 1.0))
    for i in range(segments_per_curve + 1):
        t = i / segments_per_curve
        angle = math.pi / 2.0 + t * math.pi
        v_bot.append((cx_left + R_led * math.cos(angle), cx_left + R_led * math.sin(angle), 0.0))
        v_top.append((cx_left + R_led * math.cos(angle), cx_left + R_led * math.sin(angle), 1.0))
    for i in range(steps_straight + 1):
        t = i / steps_straight
        x = cx_left + t * L_straight
        v_bot.append((x, -R_led, 0.0))
        v_top.append((x, -R_led, 1.0))
    for i in range(segments_per_curve + 1):
        t = i / segments_per_curve
        angle = -math.pi / 2.0 + t * math.pi
        v_bot.append((cx_right + R_led * math.cos(angle), cx_right + R_led * math.sin(angle), 0.0))
        v_top.append((cx_right + R_led * math.cos(angle), cx_right + R_led * math.sin(angle), 1.0))

    bm_b = [bm_led.verts.new(v) for v in v_bot]
    bm_t = [bm_led.verts.new(v) for v in v_top]
    bm_led.verts.ensure_lookup_table()
    for i in range(len(v_bot) - 1):
        bm_led.faces.new((bm_b[i], bm_t[i], bm_t[i+1], bm_b[i+1]))
    bm_led.to_mesh(mesh_led)
    bm_led.free()
    obj_led.data.materials.append(mat_led)

    # 7. Build 4 Floodlight Towers
    for idx, (tx, ty) in enumerate([(-65.0, -60.0), (65.0, -60.0), (-65.0, 60.0), (65.0, 60.0)], start=1):
        bpy.ops.mesh.primitive_cylinder_add(radius=1.2, depth=35.0, location=(tx, ty, 17.5))
        pillar = bpy.context.active_object
        pillar.name = f"Floodlight_Tower_{idx}_Pillar"
        pillar.data.materials.append(mat_steel)

        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(tx, ty - (0.55 if ty > 0 else -0.55), 35.5))
        panel = bpy.context.active_object
        panel.name = f"Floodlight_Tower_{idx}_Panel"
        panel.scale = (5.6, 1.0, 3.6)
        panel.rotation_euler = (math.radians(90 if ty > 0 else -90), 0, 0)
        panel.data.materials.append(mat_floodlight)

    # 8. Setup Lighting & Broadcast Camera
    bpy.ops.object.light_add(type='SUN', radius=1.0, location=(0, 0, 50.0))
    sun = bpy.context.active_object
    sun.name = "Olympic_Sun_Light"
    sun.data.energy = 5.0
    sun.data.color = (1.0, 0.96, 0.90)
    sun.rotation_euler = (math.radians(48.0), math.radians(25.0), math.radians(15.0))

    bpy.ops.object.camera_add(location=(25.0, -68.0, 18.0))
    cam = bpy.context.active_object
    cam.name = "DiamondLeague_Broadcast_Camera"
    cam.data.lens = 75.0
    cam.rotation_euler = (math.radians(74.0), 0, math.radians(22.0))
    bpy.context.scene.camera = cam

    print("RunCyra Olympic Master Stadium built successfully!")

if __name__ == "__main__":
    build_runcyra_master_stadium()
