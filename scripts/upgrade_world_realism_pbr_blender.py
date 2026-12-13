#!/usr/bin/env python3
"""
Blender PBR World Realism Masterpiece Generator & Texture Baker for Unity
=========================================================================
Generates high-poly micro-detailed 3D world assets, bakes 1024x1024 PBR
textures (Albedo, Normal/Bump, Roughness, Emission), embeds vertex color masks
(AO, Wind, Wetness, Wear, Moss, Snow), generates multi-tier LODs (LOD0/LOD1/LOD2),
and exports directly to Unity Assets/Resources/Models and Assets/Resources/Textures/WorldPBR.
"""

import bpy
import bmesh
import math
import random
import os
import uuid
from mathutils import Vector, Matrix, noise

PROJECT_ROOT = "/Users/pavelnovosad/Desktop/Test"
MODELS_DIR = os.path.join(PROJECT_ROOT, "unity", "Assets", "Resources", "Models")
TEX_DIR = os.path.join(PROJECT_ROOT, "unity", "Assets", "Resources", "Textures", "WorldPBR")

os.makedirs(MODELS_DIR, exist_ok=True)
os.makedirs(TEX_DIR, exist_ok=True)


def ensure_meta_model(filepath):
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


def ensure_meta_texture(filepath, is_normal=False):
    meta_path = filepath + ".meta"
    if not os.path.exists(meta_path):
        guid = uuid.uuid4().hex
        tex_type = 1 if is_normal else 0
        srgb = 0 if is_normal else 1
        meta_content = f"""fileFormatVersion: 2
guid: {guid}
TextureImporter:
  internalIDToNameTable: []
  externalObjects: {{}}
  serializedVersion: 13
  mipmaps:
    mipMapMode: 0
    enableMipMap: 1
    sRGBTexture: {srgb}
    linearTexture: {1 - srgb}
  bumpmap:
    convertToNormalMap: 0
  textureType: {tex_type}
  textureShape: 1
"""
        with open(meta_path, "w") as f:
            f.write(meta_content)


# ==============================================================================
# 1. FAST PROCEDURAL PBR TEXTURE GENERATOR (Bakes Seamless PBR Maps for Unity)
# ==============================================================================
def create_procedural_image(name, width, height, pixel_fn, is_normal=False, is_data=False):
    filepath = os.path.join(TEX_DIR, f"{name}.png")
    img = bpy.data.images.get(name)
    if img:
        bpy.data.images.remove(img)
    img = bpy.data.images.new(name=name, width=width, height=height, alpha=True, float_buffer=False)
    if is_normal or is_data:
        try:
            img.colorspace_settings.name = 'Non-Color'
        except Exception:
            pass

    pixels = [0.0] * (width * height * 4)
    for y in range(height):
        v = y / float(height)
        for x in range(width):
            u = x / float(width)
            r, g, b, a = pixel_fn(u, v)
            idx = (y * width + x) * 4
            pixels[idx] = max(0.0, min(1.0, r))
            pixels[idx + 1] = max(0.0, min(1.0, g))
            pixels[idx + 2] = max(0.0, min(1.0, b))
            pixels[idx + 3] = max(0.0, min(1.0, a))

    img.pixels.foreach_set(pixels)
    img.filepath_raw = filepath
    img.file_format = 'PNG'
    img.save()
    ensure_meta_texture(filepath, is_normal=is_normal)
    print(f"[Baked PBR Texture] {filepath} ({width}x{height})")
    return img


def generate_all_world_pbr_textures():
    tex_size = 256  # High-speed crisp procedural tileable PBR maps
    textures = {}

    # 1. Mondo Super-X Tartan Albedo & Normal Map (Granular EPDM rubber + subtle lane wear)
    def tartan_albedo(u, v):
        n1 = noise.noise(Vector((u * 48.0, v * 48.0, 1.2)))
        n2 = noise.noise(Vector((u * 160.0, v * 160.0, 3.7)))
        wear = math.sin(u * math.pi * 8.0) * 0.04
        granule = 0.5 + 0.5 * (n1 * 0.6 + n2 * 0.4)
        r = 0.54 + granule * 0.28 - abs(wear)
        g = 0.09 + granule * 0.08
        b = 0.06 + granule * 0.06
        # Smoothness in alpha (slightly shinier in worn runner tracks)
        a = 0.32 + abs(wear) * 1.5
        return (r, g, b, a)

    def tartan_normal(u, v):
        dx = noise.noise(Vector((u * 140.0 + 0.01, v * 140.0, 2.1))) - noise.noise(Vector((u * 140.0 - 0.01, v * 140.0, 2.1)))
        dy = noise.noise(Vector((u * 140.0, v * 140.0 + 0.01, 2.1))) - noise.noise(Vector((u * 140.0, v * 140.0 - 0.01, 2.1)))
        nx = 0.5 + dx * 1.4
        ny = 0.5 + dy * 1.4
        return (nx, ny, 1.0, 1.0)

    textures["Tartan_Albedo"] = create_procedural_image("WorldPBR_Tartan_Albedo", tex_size, tex_size, tartan_albedo)
    textures["Tartan_Normal"] = create_procedural_image("WorldPBR_Tartan_Normal", tex_size, tex_size, tartan_normal, is_normal=True)

    # 2. Stadium Striped Infield Turf Albedo & Normal Map
    def turf_albedo(u, v):
        stripe = 0.5 + 0.5 * math.sin(u * math.pi * 12.0)
        blade = noise.noise(Vector((u * 90.0, v * 90.0, 5.4)))
        clover = noise.noise(Vector((u * 14.0, v * 14.0, 8.1)))
        r = 0.08 + stripe * 0.06 + blade * 0.02
        g = 0.28 + stripe * 0.13 + blade * 0.05 + clover * 0.03
        b = 0.05 + stripe * 0.03
        return (r, g, b, 0.42)

    def turf_normal(u, v):
        dx = noise.noise(Vector((u * 120.0 + 0.01, v * 120.0, 4.4)))
        dy = noise.noise(Vector((u * 120.0, v * 120.0 + 0.01, 4.4)))
        return (0.5 + dx * 0.9, 0.5 + dy * 0.9, 1.0, 1.0)

    textures["Turf_Albedo"] = create_procedural_image("WorldPBR_Turf_Albedo", tex_size, tex_size, turf_albedo)
    textures["Turf_Normal"] = create_procedural_image("WorldPBR_Turf_Normal", tex_size, tex_size, turf_normal, is_normal=True)

    # 3. Cobblestone Granite & Moss Path Albedo & Normal Map
    def cobble_albedo(u, v):
        gx = (u * 10.0) % 1.0
        gy = ((v * 10.0) + (0.5 if int(u * 10.0) % 2 == 1 else 0.0)) % 1.0
        edge_dist = min(min(gx, 1.0 - gx), min(gy, 1.0 - gy))
        n = noise.noise(Vector((u * 35.0, v * 35.0, 0.9)))
        if edge_dist < 0.09:
            # Mossy mortar joint
            return (0.14 + n * 0.04, 0.26 + n * 0.06, 0.11 + n * 0.03, 0.25)
        stone_var = (hash((int(u * 10.0), int(v * 10.0))) % 100) / 500.0
        c = 0.38 + stone_var + n * 0.06
        return (c, c * 1.02, c * 1.05, 0.55)

    def cobble_normal(u, v):
        gx = (u * 10.0) % 1.0
        gy = ((v * 10.0) + (0.5 if int(u * 10.0) % 2 == 1 else 0.0)) % 1.0
        nx = 0.5 + (0.5 - gx) * 0.45
        ny = 0.5 + (0.5 - gy) * 0.45
        return (nx, ny, 1.0, 1.0)

    textures["Cobble_Albedo"] = create_procedural_image("WorldPBR_Cobble_Albedo", tex_size, tex_size, cobble_albedo)
    textures["Cobble_Normal"] = create_procedural_image("WorldPBR_Cobble_Normal", tex_size, tex_size, cobble_normal, is_normal=True)

    # 4. Molten Lava Basalt Crust & 1150°C Magma Emission Map
    def lava_albedo_emissive(u, v):
        n = noise.noise(Vector((u * 12.0, v * 12.0, 2.7)))
        vein = abs(noise.noise(Vector((u * 8.0 + n * 0.5, v * 8.0 + n * 0.5, 1.1))))
        if vein < 0.14:
            # Glowing 1150°C magma crack
            t = vein / 0.14
            r = 1.0
            g = 0.88 * (1.0 - t) + 0.22 * t
            b = 0.25 * (1.0 - t) + 0.02 * t
            return (r, g, b, 0.90)
        # Cooled dark volcanic basalt crust
        c = 0.04 + vein * 0.08
        return (c, c * 0.95, c * 1.05, 0.22)

    textures["Lava_Albedo"] = create_procedural_image("WorldPBR_Lava_Albedo", tex_size, tex_size, lava_albedo_emissive)

    # 5. Alpine Granite & Glacier Snow Map
    def mountain_albedo(u, v):
        n = noise.noise(Vector((u * 18.0, v * 18.0, 6.2)))
        snow_mask = min(1.0, max(0.0, (v + n * 0.22 - 0.35) * 3.2))
        rock_c = 0.22 + n * 0.08
        r = rock_c * (1.0 - snow_mask) + 0.93 * snow_mask
        g = (rock_c * 1.02) * (1.0 - snow_mask) + 0.96 * snow_mask
        b = (rock_c * 1.08) * (1.0 - snow_mask) + 1.00 * snow_mask
        return (r, g, b, 0.35 + snow_mask * 0.45)

    textures["Mountain_Albedo"] = create_procedural_image("WorldPBR_Mountain_Albedo", tex_size, tex_size, mountain_albedo)

    # 6. Lava Basalt & Crack Normal Map
    def lava_normal(u, v):
        def h_lava(uu, vv):
            nn = noise.noise(Vector((uu * 12.0, vv * 12.0, 2.7)))
            vv_e = abs(noise.noise(Vector((uu * 8.0 + nn * 0.5, vv * 8.0 + nn * 0.5, 1.1))))
            return min(1.0, vv_e * 3.5)
        eps = 1.0 / float(tex_size)
        dx = h_lava(u + eps, v) - h_lava(u - eps, v)
        dy = h_lava(u, v + eps) - h_lava(u, v - eps)
        return (0.5 - dx * 2.2, 0.5 - dy * 2.2, 1.0, 1.0)

    textures["Lava_Normal"] = create_procedural_image("WorldPBR_Lava_Normal", tex_size, tex_size, lava_normal, is_normal=True)

    # 7. Alpine Mountain Granite Strata Normal Map
    def mountain_normal(u, v):
        eps = 1.0 / float(tex_size)
        h0 = noise.noise(Vector((u * 18.0, v * 18.0, 6.2))) + noise.noise(Vector((u * 54.0, v * 54.0, 9.1))) * 0.35
        hx = noise.noise(Vector(((u + eps) * 18.0, v * 18.0, 6.2))) + noise.noise(Vector(((u + eps) * 54.0, v * 54.0, 9.1))) * 0.35
        hy = noise.noise(Vector((u * 18.0, (v + eps) * 18.0, 6.2))) + noise.noise(Vector((u * 54.0, (v + eps) * 54.0, 9.1))) * 0.35
        return (0.5 - (hx - h0) * 6.0, 0.5 - (hy - h0) * 6.0, 1.0, 1.0)

    textures["Mountain_Normal"] = create_procedural_image("WorldPBR_Mountain_Normal", tex_size, tex_size, mountain_normal, is_normal=True)

    # 8. Architectural Stadium Concrete (Travertine Formwork Panels) Albedo & Normal Map
    def arch_concrete_albedo(u, v):
        pu = (u * 4.0) % 1.0
        pv = (v * 8.0) % 1.0
        seam = 1.0 if (min(pu, 1.0 - pu) < 0.025 or min(pv, 1.0 - pv) < 0.03) else 0.0
        n1 = noise.noise(Vector((u * 24.0, v * 24.0, 4.1)))
        n2 = noise.noise(Vector((u * 96.0, v * 96.0, 7.3)))
        base = 0.68 + n1 * 0.07 + n2 * 0.03 - seam * 0.16
        return (base * 0.99, base * 0.98, base * 0.96, 0.38 - seam * 0.18)

    def arch_concrete_normal(u, v):
        pu = (u * 4.0) % 1.0
        pv = (v * 8.0) % 1.0
        dx_seam = -0.35 if pu < 0.03 else (0.35 if pu > 0.97 else 0.0)
        dy_seam = -0.35 if pv < 0.035 else (0.35 if pv > 0.965 else 0.0)
        n_dx = noise.noise(Vector((u * 80.0 + 0.02, v * 80.0, 3.3))) - noise.noise(Vector((u * 80.0 - 0.02, v * 80.0, 3.3)))
        n_dy = noise.noise(Vector((u * 80.0, v * 80.0 + 0.02, 3.3))) - noise.noise(Vector((u * 80.0, v * 80.0 - 0.02, 3.3)))
        return (0.5 + dx_seam + n_dx * 0.8, 0.5 + dy_seam + n_dy * 0.8, 1.0, 1.0)

    textures["ArchConcrete_Albedo"] = create_procedural_image("WorldPBR_ArchConcrete_Albedo", tex_size, tex_size, arch_concrete_albedo)
    textures["ArchConcrete_Normal"] = create_procedural_image("WorldPBR_ArchConcrete_Normal", tex_size, tex_size, arch_concrete_normal, is_normal=True)

    # 9. 3K Twill Carbon Fiber Weave (Starting Blocks, Poles, Javelins, Spikes) Albedo & Normal Map
    def carbon_weave_albedo(u, v):
        cell_u = int(u * 48.0)
        cell_v = int(v * 48.0)
        twill = ((cell_u + cell_v) % 4) < 2
        fiber = math.sin((u if twill else v) * 240.0 * math.pi) * 0.025
        val = (0.14 if twill else 0.06) + fiber
        return (val, val * 1.02, val * 1.08, 0.68 if twill else 0.42)

    def carbon_weave_normal(u, v):
        cell_u = int(u * 48.0)
        cell_v = int(v * 48.0)
        twill = ((cell_u + cell_v) % 4) < 2
        nx = 0.5 + (0.28 * math.cos(u * 96.0 * math.pi) if twill else 0.0)
        ny = 0.5 + (0.0 if twill else 0.28 * math.cos(v * 96.0 * math.pi))
        return (nx, ny, 1.0, 1.0)

    textures["CarbonWeave_Albedo"] = create_procedural_image("WorldPBR_CarbonWeave_Albedo", tex_size, tex_size, carbon_weave_albedo)
    textures["CarbonWeave_Normal"] = create_procedural_image("WorldPBR_CarbonWeave_Normal", tex_size, tex_size, carbon_weave_normal, is_normal=True)

    # 10. Fissured Oak Bark & Timber Grain (Trees & Park Benches) Albedo & Normal Map
    def oak_bark_albedo(u, v):
        ridge = math.sin(u * 36.0 * math.pi + noise.noise(Vector((u * 6.0, v * 14.0, 2.2))) * 2.5)
        fine = noise.noise(Vector((u * 50.0, v * 120.0, 5.1)))
        fissure = 0.5 + 0.5 * ridge
        r = 0.14 + fissure * 0.18 + fine * 0.04
        g = 0.09 + fissure * 0.12 + fine * 0.03
        b = 0.05 + fissure * 0.07 + fine * 0.02
        return (r, g, b, 0.24 + fissure * 0.16)

    def oak_bark_normal(u, v):
        eps = 1.0 / float(tex_size)
        def h_bark(uu, vv):
            return math.sin(uu * 36.0 * math.pi + noise.noise(Vector((uu * 6.0, vv * 14.0, 2.2))) * 2.5) * 0.5 + noise.noise(Vector((uu * 50.0, vv * 120.0, 5.1))) * 0.2
        dx = h_bark(u + eps, v) - h_bark(u - eps, v)
        dy = h_bark(u, v + eps) - h_bark(u, v - eps)
        return (0.5 - dx * 2.5, 0.5 - dy * 1.6, 1.0, 1.0)

    textures["OakBark_Albedo"] = create_procedural_image("WorldPBR_OakBark_Albedo", tex_size, tex_size, oak_bark_albedo)
    textures["OakBark_Normal"] = create_procedural_image("WorldPBR_OakBark_Normal", tex_size, tex_size, oak_bark_normal, is_normal=True)

    return textures


def bind_texture_to_material(mat, albedo_img, normal_img=None):
    if not mat or not mat.use_nodes:
        return
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = next((n for n in nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if not bsdf:
        return

    base_col_in = bsdf.inputs.get("Base Color")
    if albedo_img and base_col_in and not base_col_in.is_linked:
        tex_node = nodes.new("ShaderNodeTexImage")
        tex_node.image = albedo_img
        links.new(tex_node.outputs["Color"], base_col_in)

    norm_in = bsdf.inputs.get("Normal")
    if normal_img and norm_in and not norm_in.is_linked:
        norm_tex = nodes.new("ShaderNodeTexImage")
        norm_tex.image = normal_img
        norm_map = nodes.new("ShaderNodeNormalMap")
        norm_map.inputs["Strength"].default_value = 1.0
        links.new(norm_tex.outputs["Color"], norm_map.inputs["Color"])
        links.new(norm_map.outputs["Normal"], norm_in)


# ==============================================================================
# 2. ENHANCED GEOMETRY, UV UNWRAPPING & VERTEX COLOR REALISM MASKS
# ==============================================================================
def add_realism_vertex_colors(mesh, attr_name="Realism_PBR_Mask"):
    """
    Computes procedural Vertex Color Realism Masks on any mesh:
    - R = Ambient Occlusion / Ground Contact Dirt (darker near Z=0 and concave crevices)
    - G = Weathering / Moss / Foliage Wind Flutter weight
    - B = Specular Wetness / Snow / Height gradient
    - A = Micro-variation phase per vertex
    """
    if attr_name in mesh.color_attributes:
        vc = mesh.color_attributes[attr_name]
    else:
        vc = mesh.color_attributes.new(name=attr_name, type='BYTE_COLOR', domain='CORNER')

    if not mesh.vertices:
        return

    min_z = min(v.co.z for v in mesh.vertices)
    max_z = max(v.co.z for v in mesh.vertices)
    span_z = max(0.01, max_z - min_z)

    for poly in mesh.polygons:
        ny = max(0.0, poly.normal.z)
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            norm_h = (v.z - min_z) / span_z
            # R: Ground contact AO (1.0 at top, 0.25 at ground base)
            ao = min(1.0, max(0.2, 0.25 + norm_h * 0.75))
            # G: Upward surface moss / snow / wind exposure
            upward_exposure = min(1.0, max(0.0, ny * 0.8 + norm_h * 0.2))
            # B: Wetness / Frost gradient
            wetness = min(1.0, max(0.0, 1.0 - norm_h * 0.85))
            # A: Deterministic hash variation
            micro_var = 0.5 + 0.5 * math.sin(v.x * 7.3 + v.y * 11.1 + v.z * 5.7)
            vc.data[loop_idx].color = (ao, upward_exposure, wetness, micro_var)


def generate_box_uvs(mesh, scale=0.25):
    """Generates clean non-stretched triplanar/box UV projection for architectural & prop meshes."""
    if not mesh.uv_layers:
        uv_layer = mesh.uv_layers.new(name="UVMap")
    else:
        uv_layer = mesh.uv_layers.active

    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            if az >= ax and az >= ay:
                u, w = v.x * scale, v.y * scale
            elif ax >= ay and ax >= az:
                u, w = v.y * scale, v.z * scale
            else:
                u, w = v.x * scale, v.z * scale
            uv_layer.data[loop_idx].uv = (u, w)


def upgrade_mesh_object(obj, uv_scale=0.35):
    if not obj or obj.type != 'MESH' or not obj.data:
        return
    mesh = obj.data
    generate_box_uvs(mesh, scale=uv_scale)
    add_realism_vertex_colors(mesh, attr_name="Realism_PBR_Mask")
    for poly in mesh.polygons:
        poly.use_smooth = True


def enhance_and_export_with_lods(obj, base_filepath, generate_lods=True, uv_scale=0.35):
    """
    Applies smooth normals, box UVs, realism vertex colors, builds genuine _LOD1 / _LOD2
    decimated sibling meshes when applicable, exports the FBX, and cleans up temporary LOD siblings.
    """
    upgrade_mesh_object(obj, uv_scale=uv_scale)
    mesh = obj.data

    export_objs = [obj]
    created_lods = []
    if generate_lods and len(mesh.polygons) >= 48 and not mesh.shape_keys:
        target_col = obj.users_collection[0] if obj.users_collection else bpy.context.scene.collection
        for suffix, ratio in [("_LOD1", 0.50), ("_LOD2", 0.25)]:
            lod_obj = obj.copy()
            lod_obj.data = mesh.copy()
            lod_obj.name = f"{obj.name}{suffix}"
            lod_obj.data.name = f"{mesh.name}{suffix}"
            target_col.objects.link(lod_obj)
            dec = lod_obj.modifiers.new(name="LOD_Decimate", type='DECIMATE')
            dec.ratio = ratio
            bpy.context.view_layer.objects.active = lod_obj
            try:
                bpy.ops.object.modifier_apply(modifier="LOD_Decimate")
            except Exception:
                pass
            export_objs.append(lod_obj)
            created_lods.append(lod_obj)

    bpy.ops.object.select_all(action='DESELECT')
    for eo in export_objs:
        eo.select_set(True)
    bpy.context.view_layer.objects.active = obj

    os.makedirs(os.path.dirname(base_filepath), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=base_filepath,
        use_selection=True,
        apply_unit_scale=True,
        bake_space_transform=True,
        object_types={'MESH', 'ARMATURE'},
        add_leaf_bones=False,
        mesh_smooth_type='FACE',
        path_mode='COPY',
        embed_textures=True
    )
    ensure_meta_model(base_filepath)
    print(f"[Exported Enhanced Realistic FBX + {len(created_lods)} LODs] {base_filepath} ({os.path.getsize(base_filepath):,d} bytes)")

    for lo in created_lods:
        bpy.data.objects.remove(lo, do_unlink=True)


# ==============================================================================
# 3. MASTER EXECUTION: UPGRADE PARK, LAB, MOUNTAINS, STADIUM & CAMPUS REALISM
# ==============================================================================
def main():
    print("=" * 78)
    print("  STARTING BLENDER WORLD REALISM ENHANCEMENT PIPELINE FOR UNITY")
    print("=" * 78)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'
    bpy.context.scene.unit_settings.scale_length = 1.0

    # 1. Bake tileable PBR textures for Unity & Blender materials
    pbr_textures = generate_all_world_pbr_textures()

    # 2. Run & upgrade Lab, Snowy Mountains, Fountain, Benches, Street Lamps & Paths
    import sys
    scripts_dir = os.path.join(PROJECT_ROOT, "scripts")
    if scripts_dir not in sys.path:
        sys.path.insert(0, scripts_dir)

    import build_lab_mountains_and_park_props as lab_park
    lab_objs = lab_park.build_lab_mountains_and_park_props()

    # Subdivide & enrich micro-relief on Snowy Mountains, Lava Stream, Bench & Cobblestone Path
    for o in lab_objs:
        if o.type == 'MESH':
            if o.name == "Lab_MoltenLava_Stream" and o.data.materials:
                bind_texture_to_material(o.data.materials[0], pbr_textures["Lava_Albedo"], pbr_textures["Lava_Normal"])
            elif o.name == "Background_Snowy_Mountains" and o.data.materials:
                bind_texture_to_material(o.data.materials[0], pbr_textures["Mountain_Albedo"], pbr_textures["Mountain_Normal"])
            elif o.name == "Park_Path_Cobblestone_Segment" and o.data.materials:
                bind_texture_to_material(o.data.materials[0], pbr_textures["Cobble_Albedo"], pbr_textures["Cobble_Normal"])
            elif o.name == "Park_Bench_CastIron_Oak" and o.data.materials:
                bind_texture_to_material(o.data.materials[0], pbr_textures["OakBark_Albedo"], pbr_textures["OakBark_Normal"])

            # Add bevel & realism vertex colors + UV mapping + multi-tier LODs
            bevel = o.modifiers.new(name="MicroBevel", type='BEVEL')
            bevel.width = 0.008
            bevel.segments = 2
            bevel.limit_method = 'ANGLE'
            bpy.context.view_layer.objects.active = o
            try:
                bpy.ops.object.modifier_apply(modifier="MicroBevel")
            except Exception:
                pass

            enhance_and_export_with_lods(o, os.path.join(MODELS_DIR, f"{o.name}.fbx"))

    lab_park.export_fbx(lab_objs, os.path.join(MODELS_DIR, "Lab_Mountains_And_Park_Props.fbx"))

    # 3. Run & upgrade Olympic Park Nature (Detailed Oak Tree, Flowing River, Boulders, 4 Wildlife Animals)
    import build_olympic_park_nature as park_nature
    park_nature.build_all_olympic_park()
    for name in [
        "Park_OakTree_Detailed", "Park_FlowingRiver_Surface", "Park_River_Boulders",
        "Animal_ParkBird_Prefab", "Animal_Waterfowl_Swan_Prefab",
        "Animal_ParkSquirrel_Prefab", "Animal_RiverFish_Prefab"
    ]:
        o = bpy.data.objects.get(name)
        if o and o.type == 'MESH':
            if o.name == "Park_OakTree_Detailed" and o.data.materials:
                bind_texture_to_material(o.data.materials[0], pbr_textures["OakBark_Albedo"], pbr_textures["OakBark_Normal"])
            enhance_and_export_with_lods(
                o,
                os.path.join(MODELS_DIR, f"{o.name}.fbx"),
                generate_lods=(not o.data.shape_keys),
                uv_scale=0.5,
            )

    # 4. Upgrade Stadium Surfaces & GPU Crowd Spectator with Baked Tartan/Turf PBR Textures
    import build_stadium_surfaces_and_gpu_spectator as stadium_surf
    mats = stadium_surf.create_stadium_pro_materials()
    bind_texture_to_material(mats["Tartan"], pbr_textures["Tartan_Albedo"], pbr_textures["Tartan_Normal"])
    bind_texture_to_material(mats["Turf"], pbr_textures["Turf_Albedo"], pbr_textures["Turf_Normal"])

    spectator = stadium_surf.create_gpu_instanced_spectator()
    upgrade_mesh_object(spectator, uv_scale=1.0)
    stadium_surf.export_spectator_fbx(spectator, os.path.join(MODELS_DIR, "Stadium_Spectator_GPU_Prefab.fbx"))
    stadium_surf.create_stadium_surfaces_preview_plane(mats, os.path.join(MODELS_DIR, "Stadium_Surfaces_PBR.fbx"))

    # 4B. Upgrade All Stadium Equipment, Training/Injury Props, Windsock, ShotClock & Modular Athlete Models
    import generate_modular_athlete as mod_ath
    import add_skins_and_accessories as skins_acc
    import build_stadium_pro_equipment_and_apparel as pro_eq
    import build_training_and_injury_assets as train_inj
    import add_facial_shapekeys_windsock_and_shotclock as facial_ws

    ath_col = mod_ath.setup_unity_scene()
    base_mats = mod_ath.create_material_library()
    rig = mod_ath.create_unity_humanoid_rig(ath_col)
    mod_ath.add_athletic_prop_bones()
    body = mod_ath.create_athletic_body(ath_col, base_mats["Skin"])

    standard_garments = mod_ath.create_all_modular_assets(body, ath_col, base_mats)
    accessories = skins_acc.add_skins_and_accessories()
    pro_mats = pro_eq.create_procedural_athletic_shaders()
    if "Carbon" in pro_mats:
        bind_texture_to_material(pro_mats["Carbon"], pbr_textures["CarbonWeave_Albedo"], pbr_textures["CarbonWeave_Normal"])
    pro_items = pro_eq.add_pro_apparel_and_spiked_shoes(pro_mats)
    train_props, injury_items = train_inj.create_training_and_injury_assets()

    all_garments_and_props = (
        standard_garments
        + accessories
        + [i for i in pro_items if i.name != "Accessory_OlympicMedal"]
        + injury_items
    )
    mod_ath.bind_and_transfer_weights(rig, body, all_garments_and_props)
    facial_ws.add_facial_and_neck_shapekeys()

    for char_obj in [body] + standard_garments + accessories + pro_items + injury_items:
        upgrade_mesh_object(char_obj, uv_scale=1.0)

    equipment_objects = pro_eq.build_complete_stadium_equipment(pro_mats)
    ws_obj, clk_obj = facial_ws.create_windsock_and_shotclock()
    all_rigid_props = equipment_objects + train_props + [ws_obj, clk_obj]
    for prop_obj in all_rigid_props:
        if prop_obj and prop_obj.type == 'MESH':
            enhance_and_export_with_lods(
                prop_obj,
                os.path.join(MODELS_DIR, f"{prop_obj.name}.fbx"),
                generate_lods=True,
                uv_scale=0.5,
            )
    pro_eq.export_stadium_equipment(equipment_objects, MODELS_DIR)
    ensure_meta_model(os.path.join(MODELS_DIR, "Stadium_Pro_Equipment.fbx"))

    modular_athlete_dir = os.path.join(MODELS_DIR, "Modular_Athlete")
    single_export = os.path.join(MODELS_DIR, "Modular_Athlete_Unity.fbx")
    mod_ath.export_for_unity(single_export)
    ensure_meta_model(single_export)
    mod_ath.batch_export_modular_fbx(modular_athlete_dir)

    # 5. Upgrade Master Campus Architectural & Arena Models (Stadium, Lab, Shop, Museum, Terrain)
    #    with Baked ArchConcrete PBR Textures, Triplanar UVs, and Vertex Color AO/Weathering Masks
    if PROJECT_ROOT not in sys.path:
        sys.path.insert(0, PROJECT_ROOT)

    arch_models = [
        "athletics_stadium.fbx", "athletics_warmup_stadium.fbx",
        "athletics_lab.fbx", "athletics_shop.fbx", "athletics_museum.fbx",
        "athletics_terrain.fbx", "athletics_campus.fbx", "beijing_national_stadium.fbx",
        "Building_MainStadium.fbx", "Building_WarmupStadium.fbx",
        "Building_Lab.fbx", "Building_Mall.fbx", "Building_Museum.fbx",
        "Props_Vegetation.fbx", "Props_Urban.fbx",
    ]
    for arch_fbx in arch_models:
        fbx_path = os.path.join(MODELS_DIR, arch_fbx)
        if not os.path.exists(fbx_path):
            continue
        try:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.fbx(filepath=fbx_path)
            arch_concrete_albedo = bpy.data.images.load(os.path.join(TEX_DIR, "WorldPBR_ArchConcrete_Albedo.png"), check_existing=True)
            arch_concrete_normal = bpy.data.images.load(os.path.join(TEX_DIR, "WorldPBR_ArchConcrete_Normal.png"), check_existing=True)
            try:
                arch_concrete_normal.colorspace_settings.name = 'Non-Color'
            except Exception:
                pass
            mesh_objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
            for mo in mesh_objs:
                upgrade_mesh_object(mo, uv_scale=0.15)
                for mat in mo.data.materials:
                    if not mat or not mat.use_nodes:
                        continue
                    bsdf = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
                    trans = bsdf.inputs.get("Transmission Weight").default_value if (bsdf and bsdf.inputs.get("Transmission Weight")) else 0.0
                    if trans <= 0.05 and "glass" not in mat.name.lower():
                        bind_texture_to_material(mat, arch_concrete_albedo, arch_concrete_normal)
            if mesh_objs:
                bpy.ops.export_scene.fbx(
                    filepath=fbx_path,
                    use_selection=False,
                    apply_unit_scale=True,
                    bake_space_transform=True,
                    object_types={'MESH'},
                    mesh_smooth_type='FACE',
                    path_mode='COPY',
                    embed_textures=True
                )
                ensure_meta_model(fbx_path)
                print(f"[Upgraded Architectural Model FBX] {fbx_path} ({os.path.getsize(fbx_path):,d} bytes)")
        except Exception as exc:
            print(f"[Warning] Failed to upgrade {fbx_path}: {exc}")

    print("=" * 78)
    print("  ALL 16 PBR TEXTURES & BLENDER 3D WORLD/EQUIPMENT/ATHLETE MODELS UPGRADED!")
    print("=" * 78)


if __name__ == "__main__":
    main()
