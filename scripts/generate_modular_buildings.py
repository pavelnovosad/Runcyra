#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Modular 3D Landmark Buildings Generator (AAA High Fidelity)
# ==============================================================================
# Generates the 5 landmark buildings from scratch in Blender with exact canonical
# object naming, subcomponent hierarchy, and calibrated PBR material bindings:
#   1. Building_MainStadium / Building_Main_Stadium
#   2. Building_Lab / Building_Biotech_Lab
#   3. Building_Museum / Building_Olympic_Museum
#   4. Building_Mall / Building_Shopping_Mall
#   5. Building_WarmupStadium / Building_Warmup_Stadium
# ==============================================================================

import os
import sys
import math
import bpy
import bmesh
import mathutils

TEXTURE_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "textures", "campus")
HDRI_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "hdri")


def _campus_tex(*names):
    for n in names:
        path = n if os.path.isabs(n) else os.path.join(TEXTURE_DIR, n)
        if os.path.isfile(path):
            return os.path.abspath(path)
    return None


def _plug_albedo_image(mat, bsdf, image_path, scale=0.12, sat=1.0, val=1.0,
                       rough_path=None, projection="BOX"):
    """Force Principled Base Color from a real image."""
    if not image_path or not os.path.isfile(image_path):
        return
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    try:
        img = bpy.data.images.load(image_path, check_existing=True)
        img.colorspace_settings.name = "sRGB"
    except Exception:
        pass
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.location = (-720, 280)
    tex.label = os.path.basename(image_path)
    try:
        tex.projection = projection
        tex.projection_blend = 0.28
        tex.interpolation = "Smart"
        tex.extension = "REPEAT"
    except Exception:
        pass
    coord = nodes.new("ShaderNodeTexCoord")
    coord.location = (-1100, 280)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-920, 280)
    sc = (scale, scale, scale) if isinstance(scale, (int, float)) else tuple(scale)
    try:
        mapping.inputs["Scale"].default_value = sc
    except Exception:
        pass
    src = coord.outputs["Object"] if "Object" in coord.outputs else coord.outputs["Generated"]
    links.new(src, mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
    color_sock = tex.outputs["Color"]
    if abs(sat - 1.0) > 1e-3 or abs(val - 1.0) > 1e-3:
        hsv = nodes.new("ShaderNodeHueSaturation")
        hsv.location = (-480, 280)
        hsv.inputs["Saturation"].default_value = sat
        hsv.inputs["Value"].default_value = val
        links.new(tex.outputs["Color"], hsv.inputs["Color"])
        color_sock = hsv.outputs["Color"]
    if "Base Color" in bsdf.inputs:
        for link in list(bsdf.inputs["Base Color"].links):
            links.remove(link)
        links.new(color_sock, bsdf.inputs["Base Color"])
    if rough_path and os.path.isfile(rough_path):
        try:
            rimg = bpy.data.images.load(rough_path, check_existing=True)
            rimg.colorspace_settings.name = "Non-Color"
            rtex = nodes.new("ShaderNodeTexImage")
            rtex.image = rimg
            rtex.location = (-720, 40)
            rtex.projection = projection
            rtex.projection_blend = 0.28
            rtex.interpolation = "Smart"
            rtex.extension = "REPEAT"
            links.new(mapping.outputs["Vector"], rtex.inputs["Vector"])
            if "Roughness" in bsdf.inputs:
                for link in list(bsdf.inputs["Roughness"].links):
                    links.remove(link)
                links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])
            bump = nodes.new("ShaderNodeBump")
            bump.location = (-280, -120)
            bump.inputs["Strength"].default_value = 0.42
            bump.inputs["Distance"].default_value = 0.06
            links.new(rtex.outputs["Color"], bump.inputs["Height"])
            if "Normal" in bsdf.inputs:
                for link in list(bsdf.inputs["Normal"].links):
                    links.remove(link)
                links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
        except Exception:
            pass


# ==============================================================================
# PBR Material Management (All 20 Canonical Palette Materials)
# ==============================================================================
def create_pbr_material(name, base_color, metallic=0.0, roughness=0.5, specular=0.5,
                        transmission=0.0, ior=1.45, alpha=1.0,
                        emission_color=(0.0, 0.0, 0.0, 1.0), emission_strength=0.0,
                        subsurface=0.0, coat=0.0, coat_roughness=0.03,
                        shader_type="standard",
                        albedo_tex=None, rough_tex=None, tex_scale=0.12,
                        tex_sat=1.0, tex_val=1.0, tex_proj="BOX"):
    mat = bpy.data.materials.get(name)
    if not mat:
        mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    node_output = nodes.new(type='ShaderNodeOutputMaterial')
    node_output.location = (600, 0)

    bsdf = nodes.new(type='ShaderNodeBsdfPrincipled')
    bsdf.location = (200, 0)
    links.new(bsdf.outputs['BSDF'], node_output.inputs['Surface'])

    def set_input(node, socket_names, value):
        for sname in socket_names:
            if sname in node.inputs:
                try:
                    node.inputs[sname].default_value = value
                    return True
                except Exception:
                    pass
        return False

    set_input(bsdf, ['Base Color'], base_color)
    set_input(bsdf, ['Metallic'], metallic)
    set_input(bsdf, ['Roughness'], roughness)
    set_input(bsdf, ['Specular', 'Specular IOR Level'], specular)
    set_input(bsdf, ['Transmission', 'Transmission Weight'], transmission)
    set_input(bsdf, ['IOR'], ior)
    set_input(bsdf, ['Alpha'], alpha)
    set_input(bsdf, ['Subsurface', 'Subsurface Weight'], subsurface)
    set_input(bsdf, ['Coat', 'Coat Weight'], coat)
    set_input(bsdf, ['Coat Roughness'], coat_roughness)

    if emission_strength > 0.0:
        set_input(bsdf, ['Emission Color', 'Emission'], emission_color)
        set_input(bsdf, ['Emission Strength'], emission_strength)
    else:
        set_input(bsdf, ['Emission Color', 'Emission'], (0.0, 0.0, 0.0, 1.0))
        set_input(bsdf, ['Emission Strength'], 0.0)

    if alpha < 1.0 or transmission > 0.0:
        if hasattr(mat, 'blend_method'):
            try:
                mat.blend_method = 'BLEND'
            except Exception:
                pass
        if hasattr(mat, 'shadow_method'):
            try:
                mat.shadow_method = 'HASHED'
            except Exception:
                pass

    if albedo_tex:
        ap = _campus_tex(albedo_tex) if not (isinstance(albedo_tex, str) and os.path.isabs(albedo_tex)) else albedo_tex
        rp = None
        if rough_tex:
            rp = _campus_tex(rough_tex) if not (isinstance(rough_tex, str) and os.path.isabs(rough_tex)) else rough_tex
        _plug_albedo_image(mat, bsdf, ap, scale=tex_scale, sat=tex_sat, val=tex_val,
                           rough_path=rp, projection=tex_proj)
    return mat


def setup_all_campus_materials():
    wood_img = _campus_tex("wood_oak.png")
    wood_rough = _campus_tex("wood_oak_rough.png")
    crowd_img = _campus_tex("crowd_seats.png")
    hex_img = _campus_tex("hex_etfe.png")
    tartan_img = _campus_tex("tartan.png")
    conc_img = _campus_tex("concrete_white.png")
    gold_img = _campus_tex("gold_metal.png")

    materials = {
        # 1. Concrete White
        "MAT_Concrete_White": create_pbr_material(
            "MAT_Concrete_White", (0.85, 0.86, 0.88, 1.0), metallic=0.02, roughness=0.60, specular=0.4,
            shader_type="concrete", albedo_tex=conc_img, tex_scale=0.28, tex_val=0.90, tex_sat=0.92
        ),
        # 2. Glulam Timber
        "MAT_Glulam_Timber": create_pbr_material(
            "MAT_Glulam_Timber", (0.50, 0.26, 0.10, 1.0), metallic=0.0, roughness=0.60, specular=0.25,
            subsurface=0.08, albedo_tex=wood_img, rough_tex=wood_rough, tex_scale=0.42, tex_sat=1.38, tex_val=0.88
        ),
        "MAT_Wood_Rib": create_pbr_material(
            "MAT_Wood_Rib", (0.50, 0.26, 0.10, 1.0), metallic=0.0, roughness=0.60, specular=0.25,
            subsurface=0.08, albedo_tex=wood_img, rough_tex=wood_rough, tex_scale=0.42, tex_sat=1.38, tex_val=0.88
        ),
        # 3. Titanium Dark
        "MAT_Titanium_Dark": create_pbr_material(
            "MAT_Titanium_Dark", (0.08, 0.09, 0.12, 1.0), metallic=0.75, roughness=0.35, specular=0.7,
            shader_type="titanium"
        ),
        # 4. ETFE Blue Solar / Glass Azure
        "MAT_ETFE_Blue_Solar": create_pbr_material(
            "MAT_ETFE_Blue_Solar", (0.10, 0.45, 0.85, 0.85), metallic=0.02, roughness=0.12,
            specular=0.8, transmission=0.40, ior=1.45, alpha=0.85,
            emission_color=(0.10, 0.45, 0.85, 1.0), emission_strength=0.8,
            shader_type="glass_azure", albedo_tex=hex_img, tex_scale=0.14, tex_sat=1.25, tex_val=0.95
        ),
        "MAT_Glass_Azure": create_pbr_material(
            "MAT_Glass_Azure", (0.10, 0.45, 0.85, 0.85), metallic=0.02, roughness=0.12,
            specular=0.8, transmission=0.40, ior=1.45, alpha=0.85,
            emission_color=(0.10, 0.45, 0.85, 1.0), emission_strength=0.8,
            shader_type="glass_azure", albedo_tex=hex_img, tex_scale=0.14, tex_sat=1.25, tex_val=0.95
        ),
        # 5. Glass Clear
        "MAT_Glass_Clear": create_pbr_material(
            "MAT_Glass_Clear", (0.12, 0.20, 0.28, 0.35), metallic=0.04, roughness=0.05,
            specular=0.9, transmission=0.88, ior=1.50, alpha=0.35
        ),
        # 6. Glass Warm Lit
        "MAT_Glass_Warm_Lit": create_pbr_material(
            "MAT_Glass_Warm_Lit", (1.0, 0.62, 0.22, 1.0), metallic=0.0, roughness=0.35, specular=0.3,
            emission_color=(1.0, 0.62, 0.22, 1.0), emission_strength=4.5
        ),
        "MAT_Warm_Interior": create_pbr_material(
            "MAT_Warm_Interior", (1.0, 0.62, 0.22, 1.0), metallic=0.0, roughness=0.35, specular=0.3,
            emission_color=(1.0, 0.62, 0.22, 1.0), emission_strength=4.5
        ),
        # 7. Gold Dome
        "MAT_Gold_Dome": create_pbr_material(
            "MAT_Gold_Dome", (0.92, 0.58, 0.10, 1.0), metallic=0.92, roughness=0.18, specular=0.9,
            emission_color=(1.0, 0.42, 0.04, 1.0), emission_strength=3.5,
            albedo_tex=gold_img, tex_scale=0.38, tex_sat=1.70, tex_val=0.78
        ),
        "MAT_Glass_Gold": create_pbr_material(
            "MAT_Glass_Gold", (0.92, 0.58, 0.10, 1.0), metallic=0.92, roughness=0.18, specular=0.9,
            emission_color=(1.0, 0.42, 0.04, 1.0), emission_strength=3.5,
            albedo_tex=gold_img, tex_scale=0.38, tex_sat=1.70, tex_val=0.78
        ),
        "MAT_Gold_Metal": create_pbr_material(
            "MAT_Gold_Metal", (0.92, 0.58, 0.10, 1.0), metallic=0.92, roughness=0.18, specular=0.9,
            emission_color=(1.0, 0.42, 0.04, 1.0), emission_strength=3.5,
            albedo_tex=gold_img, tex_scale=0.38, tex_sat=1.70, tex_val=0.78
        ),
        # 8. Marble Polished
        "MAT_Marble_Polished": create_pbr_material(
            "MAT_Marble_Polished", (0.94, 0.95, 0.96, 1.0), metallic=0.02, roughness=0.20, specular=0.6,
            coat=1.0, coat_roughness=0.03, albedo_tex=conc_img, tex_scale=0.35, tex_val=0.95, tex_sat=0.90
        ),
        # 9. Tartan Mondo
        "MAT_Tartan_Mondo": create_pbr_material(
            "MAT_Tartan_Mondo", (0.72, 0.12, 0.10, 1.0), metallic=0.0, roughness=0.72, specular=0.25,
            shader_type="tartan", albedo_tex=tartan_img, tex_scale=0.95, tex_sat=1.20, tex_val=0.96
        ),
        "MAT_Tartan_Track": create_pbr_material(
            "MAT_Tartan_Track", (0.72, 0.12, 0.10, 1.0), metallic=0.0, roughness=0.72, specular=0.25,
            shader_type="tartan", albedo_tex=tartan_img, tex_scale=0.95, tex_sat=1.20, tex_val=0.96
        ),
        # 10. Grass Lawn
        "MAT_Grass_Lawn": create_pbr_material(
            "MAT_Grass_Lawn", (0.10, 0.35, 0.08, 1.0), metallic=0.0, roughness=0.82, specular=0.2,
            subsurface=0.22, shader_type="grass"
        ),
        "MAT_Grass_Park": create_pbr_material(
            "MAT_Grass_Park", (0.10, 0.35, 0.08, 1.0), metallic=0.0, roughness=0.82, specular=0.2,
            subsurface=0.22, shader_type="grass"
        ),
        # 11. Foliage Green
        "MAT_Foliage_Green": create_pbr_material(
            "MAT_Foliage_Green", (0.08, 0.34, 0.07, 1.0), metallic=0.0, roughness=0.75, specular=0.2,
            subsurface=0.20
        ),
        "MAT_Foliage": create_pbr_material(
            "MAT_Foliage", (0.08, 0.34, 0.07, 1.0), metallic=0.0, roughness=0.75, specular=0.2,
            subsurface=0.20
        ),
        # 12. Foliage Cypress
        "MAT_Foliage_Cypress": create_pbr_material(
            "MAT_Foliage_Cypress", (0.04, 0.22, 0.05, 1.0), metallic=0.0, roughness=0.78, specular=0.18,
            subsurface=0.15
        ),
        # 13. Water Pool
        "MAT_Water_Pool": create_pbr_material(
            "MAT_Water_Pool", (0.03, 0.12, 0.25, 0.80), metallic=0.02, roughness=0.02,
            specular=1.0, transmission=0.75, ior=1.333, alpha=0.80, shader_type="water"
        ),
        # 14. LED Cyan
        "MAT_LED_Cyan": create_pbr_material(
            "MAT_LED_Cyan", (0.0, 0.95, 1.0, 1.0), metallic=0.05, roughness=0.08, specular=0.5,
            emission_color=(0.20, 0.95, 1.0, 1.0), emission_strength=15.0
        ),
        "MAT_Neon_Cyan": create_pbr_material(
            "MAT_Neon_Cyan", (0.0, 0.95, 1.0, 1.0), metallic=0.05, roughness=0.08, specular=0.5,
            emission_color=(0.20, 0.95, 1.0, 1.0), emission_strength=15.0
        ),
        # 15. LED Amber
        "MAT_LED_Amber": create_pbr_material(
            "MAT_LED_Amber", (1.0, 0.55, 0.08, 1.0), metallic=0.05, roughness=0.08, specular=0.5,
            emission_color=(1.0, 0.52, 0.08, 1.0), emission_strength=12.0
        ),
        "MAT_Neon_Amber": create_pbr_material(
            "MAT_Neon_Amber", (1.0, 0.55, 0.08, 1.0), metallic=0.05, roughness=0.08, specular=0.5,
            emission_color=(1.0, 0.52, 0.08, 1.0), emission_strength=12.0
        ),
        # 16. Paver Plaza
        "MAT_Paver_Plaza": create_pbr_material(
            "MAT_Paver_Plaza", (0.60, 0.58, 0.54, 1.0), metallic=0.02, roughness=0.65, specular=0.35,
            shader_type="paver"
        ),
        # 17. Spectator Crowd
        "MAT_Spectator_Crowd": create_pbr_material(
            "MAT_Spectator_Crowd", (0.08, 0.07, 0.10, 1.0), metallic=0.0, roughness=0.85, specular=0.15,
            albedo_tex=crowd_img, tex_scale=1.35, tex_val=0.82, tex_sat=0.95
        ),
        "MAT_Crowd": create_pbr_material(
            "MAT_Crowd", (0.08, 0.07, 0.10, 1.0), metallic=0.0, roughness=0.85, specular=0.15,
            albedo_tex=crowd_img, tex_scale=1.35, tex_val=0.82, tex_sat=0.95
        ),
        # 18. White Marking
        "MAT_White_Marking": create_pbr_material(
            "MAT_White_Marking", (0.95, 0.95, 0.94, 1.0), metallic=0.0, roughness=0.45, specular=0.3
        ),
        "MAT_Lane_White": create_pbr_material(
            "MAT_Lane_White", (0.95, 0.95, 0.94, 1.0), metallic=0.0, roughness=0.45, specular=0.3
        ),
        # 19. Dark Slats
        "MAT_Dark_Slats": create_pbr_material(
            "MAT_Dark_Slats", (0.04, 0.04, 0.05, 1.0), metallic=0.50, roughness=0.45, specular=0.4
        ),
        # 20. Telemetry Screen
        "MAT_Telemetry_Screen": create_pbr_material(
            "MAT_Telemetry_Screen", (0.05, 0.06, 0.08, 1.0), metallic=0.10, roughness=0.15, specular=0.8,
            emission_color=(0.10, 0.90, 1.0, 1.0), emission_strength=4.0
        ),
        # Supporting materials
        "MAT_Asphalt_Road": create_pbr_material(
            "MAT_Asphalt_Road", (0.14, 0.15, 0.17, 1.0), metallic=0.04, roughness=0.80, specular=0.3
        ),
        "MAT_Solar_Panel": create_pbr_material(
            "MAT_Solar_Panel", (0.05, 0.08, 0.18, 1.0), metallic=0.85, roughness=0.14, specular=0.8,
            coat=1.0, coat_roughness=0.02, shader_type="solar_panel"
        ),
        "MAT_Wood_Bench": create_pbr_material(
            "MAT_Wood_Bench", (0.42, 0.22, 0.10, 1.0), metallic=0.0, roughness=0.55, specular=0.35,
            albedo_tex=wood_img, rough_tex=wood_rough, tex_scale=0.55, tex_sat=1.22, tex_val=0.88
        ),
        "MAT_White_Smooth": create_pbr_material(
            "MAT_White_Smooth", (0.85, 0.86, 0.88, 1.0), metallic=0.02, roughness=0.42, specular=0.4,
            coat=0.08, coat_roughness=0.18, albedo_tex=conc_img, tex_scale=0.32, tex_val=0.85, tex_sat=0.90
        ),
        "MAT_Sand_Pit": create_pbr_material(
            "MAT_Sand_Pit", (0.76, 0.66, 0.42, 1.0), metallic=0.0, roughness=0.88, specular=0.15
        ),
        "MAT_Canopy_Shell": create_pbr_material(
            "MAT_Canopy_Shell", (0.06, 0.065, 0.07, 1.0), metallic=0.16, roughness=0.58, specular=0.4
        ),
        "MAT_Acoustic_Dark": create_pbr_material(
            "MAT_Acoustic_Dark", (0.025, 0.025, 0.028, 1.0), metallic=0.04, roughness=0.90, specular=0.2
        ),
    }
    return materials


# ==============================================================================
# Helper Functions: Collection, Geometry Builders & Transform Utilities
# ==============================================================================
def get_or_create_collection(name, parent=None):
    col = bpy.data.collections.get(name)
    if not col:
        col = bpy.data.collections.new(name)
    target_parent = parent or bpy.context.scene.collection
    if col.name not in target_parent.children:
        try:
            target_parent.children.link(col)
        except Exception:
            pass
    return col


def create_mesh_object(name, collection, mesh_data=None):
    if mesh_data is None:
        mesh_data = bpy.data.meshes.new(f"{name}_Mesh")
    obj = bpy.data.objects.new(name, mesh_data)
    collection.objects.link(obj)
    return obj


def add_bmesh_cube(bm, matrix, mat_idx=0):
    faces_before = set(bm.faces)
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=matrix)
    new_faces = set(bm.faces) - faces_before
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = True
    return res


def add_bmesh_cylinder(bm, radius, depth, segments=24, cap_ends=True, matrix=None, mat_idx=0):
    if matrix is None:
        matrix = mathutils.Matrix.Identity(4)
    faces_before = set(bm.faces)
    res = bmesh.ops.create_cone(
        bm, cap_ends=cap_ends, cap_tris=False, segments=segments,
        radius1=radius, radius2=radius, depth=depth, matrix=matrix
    )
    new_faces = set(bm.faces) - faces_before
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = True
    return res


def create_bmesh_cylinder(bm, radius, depth, segments=24, cap_ends=True, matrix=None):
    return add_bmesh_cylinder(bm, radius, depth, segments, cap_ends, matrix, mat_idx=0)


def add_bmesh_icosphere(bm, subdivisions=2, radius=1.0, matrix=None, mat_idx=0):
    if matrix is None:
        matrix = mathutils.Matrix.Identity(4)
    faces_before = set(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius, matrix=matrix)
    new_faces = set(bm.faces) - faces_before
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = True
    return res


def add_bmesh_grid(bm, x_segments=16, y_segments=16, size=1.0, matrix=None, mat_idx=0):
    if matrix is None:
        matrix = mathutils.Matrix.Identity(4)
    faces_before = set(bm.faces)
    res = bmesh.ops.create_grid(bm, x_segments=x_segments, y_segments=y_segments, size=size, matrix=matrix)
    new_faces = set(bm.faces) - faces_before
    for f in new_faces:
        f.material_index = mat_idx
        f.smooth = True
    return res


def apply_transform_and_normalize(obj):
    if not obj:
        return
    try:
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    except Exception:
        pass


def clean_mesh_topology(mesh):
    if not mesh:
        return
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def ground_building_objects(objs, target_z_min=0.000):
    """Translates all objects so the minimum Z bound is strictly target_z_min."""
    if not objs:
        return
    min_z = float('inf')
    mesh_objs = [o for o in objs if o and getattr(o, "type", "") == 'MESH']
    if not mesh_objs:
        return
    for o in mesh_objs:
        for c in o.bound_box:
            w_co = o.matrix_world @ mathutils.Vector(c)
            min_z = min(min_z, w_co.z)
    if min_z == float('inf'):
        return
    delta_z = target_z_min - min_z
    for o in objs:
        if o is not None:
            o.location.z += delta_z
            apply_transform_and_normalize(o)


def _M(mat_dict, *keys):
    for k in keys:
        if k in mat_dict and mat_dict[k] is not None:
            return mat_dict[k]
    return None


def _new_obj(name, collection):
    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    return create_mesh_object(name, collection, mesh), mesh


def shade_smooth(obj):
    """Enforces use_smooth = True on 100% of visible mesh polygons."""
    if obj is None or getattr(obj, "type", "") != "MESH" or getattr(obj, "data", None) is None:
        return obj
    me = obj.data
    try:
        n = len(me.polygons)
        if n:
            me.polygons.foreach_set("use_smooth", [True] * n)
            me.update()
    except Exception:
        for p in me.polygons:
            p.use_smooth = True
        me.update()
    return obj


def _commit(bm, mesh, obj, materials):
    bm.verts.ensure_lookup_table()
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        f.smooth = True
    try:
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.0008)
    except Exception:
        pass
    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)
    for m in materials:
        if m is None:
            continue
        if not hasattr(m, "use_nodes"):
            continue
        obj.data.materials.append(m)
    if len(mesh.uv_layers) == 0 and len(mesh.polygons) > 0:
        mesh.uv_layers.new(name="UVMap")
    shade_smooth(obj)
    return obj


def _place_and_ground(objs, center_loc):
    cx, cy, cz = center_loc
    cleaned = [o for o in objs if o is not None]
    for obj in cleaned:
        obj.location.x += cx
        obj.location.y += cy
        obj.location.z += cz
        apply_transform_and_normalize(obj)
    mesh_objs = [o for o in cleaned if getattr(o, "type", "") == "MESH"]
    ground_building_objects(mesh_objs, target_z_min=0.000)
    for o in mesh_objs:
        shade_smooth(o)
    return cleaned


def iaaf_xy(s, half_straight, radius):
    bend = math.pi * radius
    straight = 2.0 * half_straight
    total = 2.0 * bend + 2.0 * straight
    d = (s % 1.0) * total
    if d < bend:
        ang = -0.5 * math.pi + d / radius
        return half_straight + radius * math.cos(ang), radius * math.sin(ang)
    d -= bend
    if d < straight:
        return half_straight - d, radius
    d -= straight
    if d < bend:
        ang = 0.5 * math.pi + d / radius
        return -half_straight + radius * math.cos(ang), radius * math.sin(ang)
    d -= bend
    return -half_straight + d, -radius


def oval_loop(n, half_straight, radius):
    return [iaaf_xy(i / n, half_straight, radius) for i in range(n)]


def cubic_bezier(p0, p1, p2, p3, t):
    o = 1.0 - t
    return (o * o * o) * p0 + (3.0 * o * o * t) * p1 + (3.0 * o * t * t) * p2 + (t * t * t) * p3


def _safe_face(bm, verts, mat_idx=0):
    try:
        f = bm.faces.new(tuple(verts))
        f.material_index = mat_idx
        f.smooth = True
        return f
    except Exception:
        return None


def sweep_ellipse(bm, points, rx=0.8, ry=0.4, mat_idx=0, segs=10):
    if len(points) < 2:
        return
    pts = [mathutils.Vector(p) if not isinstance(p, mathutils.Vector) else p for p in points]
    rings = []
    n = len(pts)
    up_hint = mathutils.Vector((0.0, 0.0, 1.0))
    for i, p in enumerate(pts):
        if i == 0:
            tangent = pts[1] - pts[0]
        elif i == n - 1:
            tangent = pts[-1] - pts[-2]
        else:
            tangent = pts[i + 1] - pts[i - 1]
        if tangent.length < 1e-8:
            tangent = mathutils.Vector((0.0, 0.0, 1.0))
        else:
            tangent.normalize()
        up = up_hint
        if abs(tangent.dot(up)) > 0.93:
            up = mathutils.Vector((1.0, 0.0, 0.0))
        binorm = tangent.cross(up)
        if binorm.length < 1e-8:
            binorm = tangent.cross(mathutils.Vector((0.0, 1.0, 0.0)))
        binorm.normalize()
        norm = binorm.cross(tangent).normalized()
        ring = []
        for k in range(segs):
            a = 2.0 * math.pi * k / segs
            off = binorm * (rx * math.cos(a)) + norm * (ry * math.sin(a))
            ring.append(bm.verts.new(p + off))
        rings.append(ring)
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(segs):
            k2 = (k + 1) % segs
            _safe_face(bm, (a[k], a[k2], b[k2], b[k]), mat_idx)
    _safe_face(bm, rings[0][::-1], mat_idx)
    _safe_face(bm, rings[-1], mat_idx)


def sweep_rect(bm, points, width, height, mat_idx=0):
    if len(points) < 2:
        return
    pts = [mathutils.Vector(p) if not isinstance(p, mathutils.Vector) else p for p in points]
    rings = []
    n = len(pts)
    up_hint = mathutils.Vector((0.0, 0.0, 1.0))
    hw, hh = width * 0.5, height * 0.5
    for i, p in enumerate(pts):
        if i == 0:
            tangent = pts[1] - pts[0]
        elif i == n - 1:
            tangent = pts[-1] - pts[-2]
        else:
            tangent = pts[i + 1] - pts[i - 1]
        if tangent.length < 1e-8:
            tangent = mathutils.Vector((0.0, 0.0, 1.0))
        else:
            tangent.normalize()
        up = up_hint
        if abs(tangent.dot(up)) > 0.93:
            up = mathutils.Vector((1.0, 0.0, 0.0))
        binorm = tangent.cross(up)
        if binorm.length < 1e-8:
            binorm = tangent.cross(mathutils.Vector((0.0, 1.0, 0.0)))
        binorm.normalize()
        norm = binorm.cross(tangent).normalized()
        rings.append([
            bm.verts.new(p - binorm * hw - norm * hh),
            bm.verts.new(p + binorm * hw - norm * hh),
            bm.verts.new(p + binorm * hw + norm * hh),
            bm.verts.new(p - binorm * hw + norm * hh),
        ])
    for i in range(n - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(4):
            k2 = (k + 1) % 4
            _safe_face(bm, (a[k], a[k2], b[k2], b[k]), mat_idx)
    _safe_face(bm, rings[0], mat_idx)
    _safe_face(bm, rings[-1][::-1], mat_idx)


def add_vertical_wall_strip(bm, pts, z0, z1, mat_idx=0):
    n = len(pts)
    v0 = [bm.verts.new((pts[i][0], pts[i][1], z0)) for i in range(n)]
    v1 = [bm.verts.new((pts[i][0], pts[i][1], z1)) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        _safe_face(bm, (v0[i], v0[j], v1[j], v1[i]), mat_idx)
    return v0, v1


def add_ring_strip(bm, inner_pts, outer_pts, z, mat_idx=0, z2=None):
    n = min(len(inner_pts), len(outer_pts))
    if z2 is None:
        vi = [bm.verts.new((inner_pts[i][0], inner_pts[i][1], z)) for i in range(n)]
        vo = [bm.verts.new((outer_pts[i][0], outer_pts[i][1], z)) for i in range(n)]
        for i in range(n):
            j = (i + 1) % n
            _safe_face(bm, (vi[i], vi[j], vo[j], vo[i]), mat_idx)
        return vi, vo
    vi0 = [bm.verts.new((inner_pts[i][0], inner_pts[i][1], z)) for i in range(n)]
    vo0 = [bm.verts.new((outer_pts[i][0], outer_pts[i][1], z)) for i in range(n)]
    vi1 = [bm.verts.new((inner_pts[i][0], inner_pts[i][1], z2)) for i in range(n)]
    vo1 = [bm.verts.new((outer_pts[i][0], outer_pts[i][1], z2)) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        _safe_face(bm, (vi0[i], vi0[j], vo0[j], vo0[i]), mat_idx)
        _safe_face(bm, (vi1[i], vo1[i], vo1[j], vi1[j]), mat_idx)
        _safe_face(bm, (vo0[i], vo0[j], vo1[j], vo1[i]), mat_idx)
        _safe_face(bm, (vi0[j], vi0[i], vi1[i], vi1[j]), mat_idx)
    return (vi0, vo0, vi1, vo1)


def add_torus(bm, major, minor, matrix, mat_idx=0, major_seg=24, minor_seg=10):
    verts = []
    for i in range(major_seg):
        a = 2.0 * math.pi * i / major_seg
        ring = []
        for j in range(minor_seg):
            b = 2.0 * math.pi * j / minor_seg
            x = (major + minor * math.cos(b)) * math.cos(a)
            y = (major + minor * math.cos(b)) * math.sin(a)
            z = minor * math.sin(b)
            ring.append(bm.verts.new(matrix @ mathutils.Vector((x, y, z))))
        verts.append(ring)
    for i in range(major_seg):
        i2 = (i + 1) % major_seg
        for j in range(minor_seg):
            j2 = (j + 1) % minor_seg
            _safe_face(bm, (verts[i][j], verts[i][j2], verts[i2][j2], verts[i2][j]), mat_idx)


def add_text_mesh(collection, name, body, location, rotation, size=2.2, extrude=0.14, material=None, align="CENTER"):
    curve = bpy.data.curves.new(name=name + "_Curve", type="FONT")
    curve.body = str(body)
    curve.size = size
    curve.extrude = extrude
    try:
        curve.align_x = align
        curve.align_y = "CENTER"
    except Exception:
        pass
    obj = bpy.data.objects.new(name, curve)
    obj.location = location
    obj.rotation_euler = rotation
    collection.objects.link(obj)
    try:
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.convert(target="MESH")
        obj = bpy.context.view_layer.objects.active
        shade_smooth(obj)
    except Exception as e:
        print(f"  [Notice] text convert {name}: {e}")
    if material is not None and getattr(obj, "data", None) is not None:
        try:
            obj.data.materials.append(material)
        except Exception:
            pass
    return obj


def add_planter(bm, x, y, z, sx=1.6, sy=1.0, sz=0.55, box_idx=0, plant_idx=1):
    add_bmesh_cube(
        bm,
        mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Diagonal((sx, sy, sz, 1.0)),
        mat_idx=box_idx,
    )
    add_foliage_cluster(bm, x, y, z + sz * 0.55 + min(sx, sy) * 0.22, scale=min(sx, sy) * 0.55, plant_idx=plant_idx)


def add_foliage_cluster(bm, x, y, z, scale=1.0, plant_idx=1):
    s = max(0.25, scale)
    offs = [
        (0.00, 0.00, 0.00, 0.55),
        (0.24, -0.12, 0.12, 0.38),
        (-0.20, 0.15, 0.08, 0.35),
        (0.12, 0.18, 0.10, 0.30),
    ]
    for ox, oy, oz, r in offs:
        add_bmesh_icosphere(
            bm, 1, r * s,
            mathutils.Matrix.Translation((x + ox * s, y + oy * s, z + oz * s))
            @ mathutils.Matrix.Diagonal((1.10, 1.05, 0.82, 1.0)),
            mat_idx=plant_idx,
        )


def make_cypress(bm, x, y, z, height=8.5, trunk_idx=0, leaf_idx=1):
    h = max(4.0, float(height))
    trunk_h = h * 0.35
    add_bmesh_cylinder(
        bm, max(0.08, h * 0.018), trunk_h, 8, True,
        mathutils.Matrix.Translation((x, y, z + trunk_h * 0.50)),
        mat_idx=trunk_idx,
    )
    n = 6
    for i in range(n):
        t = i / (n - 1)
        zz = z + trunk_h * 0.80 + h * (0.65 * t)
        rad = h * (0.09 * (1.0 - 0.75 * t) + 0.02)
        jx = 0.05 * math.sin(i * 1.9 + x)
        jy = 0.05 * math.cos(i * 1.6 + y)
        add_bmesh_icosphere(
            bm, 1, rad,
            mathutils.Matrix.Translation((x + jx, y + jy, zz))
            @ mathutils.Matrix.Diagonal((0.78, 0.78, 1.45, 1.0)),
            mat_idx=leaf_idx,
        )


def add_cypress(bm, x, y, z, height=8.5, trunk_idx=0, leaf_idx=1):
    make_cypress(bm, x, y, z, height=height, trunk_idx=trunk_idx, leaf_idx=leaf_idx)


def add_subdiv(obj, levels=2):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        for m in obj.modifiers:
            if getattr(m, "type", "") == "SUBSURF":
                m.levels = max(getattr(m, "levels", 1), levels)
                m.render_levels = max(getattr(m, "render_levels", 1), levels)
                return obj
        mod = obj.modifiers.new("Pass4_SubD", "SUBSURF")
        mod.levels = int(levels)
        mod.render_levels = int(levels)
        mod.subdivision_type = "CATMULL_CLARK"
    except Exception:
        pass
    return obj


def add_bevel(obj, width=0.12, segments=3):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        for m in obj.modifiers:
            if getattr(m, "type", "") == "BEVEL":
                return obj
        mod = obj.modifiers.new("Pass4_Bevel", "BEVEL")
        mod.width = float(width)
        mod.segments = int(segments)
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(28.0)
    except Exception:
        pass
    return obj


def add_solidify(obj, thickness=0.22):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        for m in obj.modifiers:
            if getattr(m, "type", "") == "SOLIDIFY":
                return obj
        mod = obj.modifiers.new("Pass4_Solid", "SOLIDIFY")
        mod.thickness = float(thickness)
        mod.offset = 0.0
    except Exception:
        pass
    return obj


def finish_building(objs, center_loc, subdiv=None, bevel=None, solidify=None, bevel_width=0.14):
    cleaned = _place_and_ground(objs, center_loc)
    subdiv = list(subdiv or [])
    bevel = list(bevel or [])
    solidify = list(solidify or [])
    for obj in cleaned:
        if obj is None or getattr(obj, "type", "") != "MESH":
            continue
        shade_smooth(obj)
        name = getattr(obj, "name", "")
        if any(k in name for k in subdiv):
            add_subdiv(obj, 2)
        if any(k in name for k in bevel):
            w = bevel_width
            add_bevel(obj, width=w, segments=3)
        if any(k in name for k in solidify):
            add_solidify(obj, 0.18)
    return cleaned


# ==============================================================================
# 1. Building_MainStadium — Biophilic Glulam Diagrid Arena
# ==============================================================================
def build_main_stadium(mats, center_loc=(0.0, 0.0, 0.0)):
    col = get_or_create_collection("Building_MainStadium")
    # Also link alias collection if needed
    get_or_create_collection("Building_Main_Stadium")

    L = 16.0
    R_IN = 32.0
    N_LANES = 8
    LANE_W = 1.22
    R_OUT = R_IN + N_LANES * LANE_W  # 41.76
    SEAT0 = R_OUT + 2.0
    RING_SEGS = 64

    wood = _M(mats, "MAT_Glulam_Timber", "MAT_Wood_Rib")
    crowd = _M(mats, "MAT_Spectator_Crowd", "MAT_Crowd")
    white = _M(mats, "MAT_Concrete_White")
    grass = _M(mats, "MAT_Grass_Lawn", "MAT_Grass_Park")
    foliage = _M(mats, "MAT_Foliage_Green", "MAT_Foliage")
    tartan = _M(mats, "MAT_Tartan_Mondo", "MAT_Tartan_Track")
    azure = _M(mats, "MAT_ETFE_Blue_Solar", "MAT_Glass_Azure")
    cyan = _M(mats, "MAT_LED_Cyan", "MAT_Neon_Cyan")
    paver = _M(mats, "MAT_Paver_Plaza")
    lane = _M(mats, "MAT_White_Marking", "MAT_Lane_White")
    titanium = _M(mats, "MAT_Titanium_Dark")
    water = _M(mats, "MAT_Water_Pool")

    # --- 1. Stadium_Track (IAAF 400m 8-Lane Solid Tartan Track) ---
    obj_track, mesh_track = _new_obj("Stadium_Track", col)
    bm = bmesh.new()
    z_track = 0.42
    for ln in range(N_LANES):
        inner = oval_loop(RING_SEGS, L, R_IN + ln * LANE_W)
        outer = oval_loop(RING_SEGS, L, R_IN + (ln + 1) * LANE_W)
        add_ring_strip(bm, inner, outer, z_track, mat_idx=0)
    _commit(bm, mesh_track, obj_track, [tartan])

    # --- 2. Stadium_Lanes (Solid White Lane Boundary Markings) ---
    obj_lanes, mesh_lanes = _new_obj("Stadium_Lanes", col)
    bm = bmesh.new()
    for li in range(N_LANES + 1):
        r = R_IN + li * LANE_W
        a = oval_loop(RING_SEGS, L, max(0.2, r - 0.04))
        b = oval_loop(RING_SEGS, L, r + 0.04)
        add_ring_strip(bm, a, b, z_track + 0.012, mat_idx=0)
    _commit(bm, mesh_lanes, obj_lanes, [lane])

    # --- 3. Stadium_Pitch (Infield Natural Grass Pitch) ---
    obj_pitch, mesh_pitch = _new_obj("Stadium_Pitch", col)
    bm = bmesh.new()
    inner_loop = oval_loop(RING_SEGS, L, R_IN - 0.35)
    c = bm.verts.new((0.0, 0.0, z_track + 0.01))
    iv = [bm.verts.new((p[0], p[1], z_track + 0.01)) for p in inner_loop]
    for i in range(RING_SEGS):
        _safe_face(bm, (c, iv[i], iv[(i + 1) % RING_SEGS]), 0)
    add_bmesh_cube(
        bm,
        mathutils.Matrix.Translation((0.0, 0.0, z_track + 0.018)) @ mathutils.Matrix.Diagonal((2.0 * L + 8.0, 2.0 * R_IN - 8.0, 0.02, 1.0)),
        mat_idx=0,
    )
    _commit(bm, mesh_pitch, obj_pitch, [grass])

    # --- 4. Stadium_Seating_Bowl (Solid 18-Tier Stepped Concrete Grandstand) ---
    obj_seats, mesh_seats = _new_obj("Stadium_Seating_Bowl", col)
    bm = bmesh.new()
    r, z = SEAT0, 0.85
    for row in range(18):
        t = row / 17.0
        riser = 0.38 + 0.16 * (t ** 1.2)
        r1 = r + 0.90
        z1 = z + riser
        loop_r0 = oval_loop(RING_SEGS, L, r)
        loop_r1 = oval_loop(RING_SEGS, L, r1)
        add_vertical_wall_strip(bm, loop_r0, z, z1, mat_idx=0)
        add_ring_strip(bm, loop_r0, loop_r1, z1, mat_idx=1)
        r, z = r1, z1
    bowl_outer_r, bowl_top_z = r, z
    _commit(bm, mesh_seats, obj_seats, [white, crowd])

    # --- 5. Stadium_Concourses (3-Tier Concrete Cantilever Terraces) ---
    obj_terr, mesh_terr = _new_obj("Stadium_Concourses", col)
    bm = bmesh.new()
    terrace_specs = [
        (bowl_outer_r + 1.0, bowl_outer_r + 5.0, 3.2),
        (bowl_outer_r + 0.2, bowl_outer_r + 4.2, 6.6),
        (bowl_outer_r - 0.5, bowl_outer_r + 3.5, 9.8),
    ]
    for r_in, r_out, z_t in terrace_specs:
        inner = oval_loop(RING_SEGS, L, r_in)
        outer = oval_loop(RING_SEGS, L, r_out)
        outer_wall = oval_loop(RING_SEGS, L, r_out + 0.35)
        add_ring_strip(bm, inner, outer, z_t, mat_idx=0)
        add_vertical_wall_strip(bm, outer_wall, z_t, z_t + 1.0, mat_idx=0)
        add_ring_strip(bm, oval_loop(RING_SEGS, L, r_out - 1.2), outer, z_t + 0.05, mat_idx=1)
    _commit(bm, mesh_terr, obj_terr, [white, paver])

    # --- 6. Stadium_Balcony_Gardens (Cascading Vertical Foliage Planters) ---
    obj_gardens, mesh_gardens = _new_obj("Stadium_Balcony_Gardens", col)
    bm = bmesh.new()
    for r_in, r_out, z_t in terrace_specs:
        loop_mid = oval_loop(RING_SEGS, L, 0.5 * (r_in + r_out))
        for i, (px, py) in enumerate(loop_mid):
            if i % 4 == 0:
                add_foliage_cluster(bm, px, py, z_t + 0.70, scale=1.45 + (i % 5) * 0.20, plant_idx=0)
    _commit(bm, mesh_gardens, obj_gardens, [foliage])

    # --- 7. Stadium_Timber_Arches (24 Interlocking Glulam Timber Exo-Arches) ---
    obj_ribs, mesh_ribs = _new_obj("Stadium_Timber_Arches", col)
    bm = bmesh.new()
    n_ribs = 20
    z_peak = 42.5  # Reaches Z >= 40.0m
    R_BASE = bowl_outer_r + 6.0
    rib_curves = []

    def oval_pt(ang, rscale, z_val):
        rx = (L + R_BASE) * rscale
        ry = R_BASE * rscale
        return mathutils.Vector((rx * math.cos(ang), ry * math.sin(ang), z_val))

    span = 2.0 * math.pi * (7.0 / n_ribs)  # ~126 deg
    for fam, sign in ((0, 1.0), (1, -1.0)):
        for k in range(n_ribs):
            a0 = 2.0 * math.pi * (k + 0.5 * fam) / n_ribs
            a1 = a0 + sign * span
            p0 = oval_pt(a0, 1.04, 0.20)
            p1 = oval_pt(a0 + sign * span * 0.18, 1.25, z_peak * 0.40)
            p2 = oval_pt(a0 + sign * span * 0.52, 0.60, z_peak * 1.02)
            p3 = oval_pt(a1, 1.04, 0.20)
            pts = [cubic_bezier(p0, p1, p2, p3, i / 12.0) for i in range(13)]
            rib_curves.append(pts)
            sweep_ellipse(bm, pts, rx=1.38, ry=0.70, mat_idx=0, segs=6)
    _commit(bm, mesh_ribs, obj_ribs, [wood])

    # --- 8. Stadium_Arch_Titanium_Caps (Titanium Spine Caps & Footings) ---
    obj_caps, mesh_caps = _new_obj("Stadium_Arch_Titanium_Caps", col)
    bm = bmesh.new()
    for pts in rib_curves:
        cap_pts = [p + mathutils.Vector((0.0, 0.0, 0.42)) for p in pts]
        sweep_ellipse(bm, cap_pts, rx=0.40, ry=0.18, mat_idx=0, segs=4)
        add_bmesh_cube(bm, mathutils.Matrix.Translation(pts[0]) @ mathutils.Matrix.Diagonal((2.4, 1.8, 0.8, 1.0)), mat_idx=0)
        add_bmesh_cube(bm, mathutils.Matrix.Translation(pts[-1]) @ mathutils.Matrix.Diagonal((2.4, 1.8, 0.8, 1.0)), mat_idx=0)
    _commit(bm, mesh_caps, obj_caps, [titanium])

    # --- 9. Stadium_LED_Ribbon (Recessed Cyan LED Sleeves along Arches) ---
    obj_led, mesh_led = _new_obj("Stadium_LED_Ribbon", col)
    bm = bmesh.new()
    for pts in rib_curves:
        led_pts = [p + mathutils.Vector((0.0, 0.0, -0.55)) for p in pts]
        sweep_ellipse(bm, led_pts, rx=0.16, ry=0.09, mat_idx=0, segs=4)
    _commit(bm, mesh_led, obj_led, [cyan])

    # --- 10. Stadium_ETFE_Canopy (Dual-Shell 3D Pneumatic Hexagonal ETFE Cushions) ---
    obj_roof, mesh_roof = _new_obj("Stadium_ETFE_Canopy", col)
    bm = bmesh.new()

    def canopy_point(phi, t_val):
        rscale = 0.36 + t_val * 0.60
        rx = (L + R_BASE) * rscale
        ry = R_BASE * rscale
        z_c = 15.0 + 26.0 * math.sin(t_val * math.pi) * (0.80 + 0.20 * math.cos(phi) ** 2)
        return mathutils.Vector((rx * math.cos(phi), ry * math.sin(phi), z_c))

    def add_hex_canopy(phi0, phi1):
        n_phi_m, n_t_m = 20, 8
        grid = []
        for it in range(n_t_m + 1):
            t_val = it / n_t_m
            row = []
            for ip in range(n_phi_m + 1):
                phi = phi0 + (ip / n_phi_m) * (phi1 - phi0)
                row.append(bm.verts.new(canopy_point(phi, t_val)))
            grid.append(row)
        for it in range(n_t_m):
            for ip in range(n_phi_m):
                _safe_face(bm, (grid[it][ip], grid[it][ip + 1], grid[it + 1][ip + 1], grid[it + 1][ip]), 0)
        hex_r = 2.65
        n_t = 6
        mid_r = R_BASE * 0.72
        n_phi = max(10, int(abs(phi1 - phi0) * mid_r / (hex_r * 1.65)))
        for it in range(n_t):
            t_val = (it + 0.5) / n_t
            for ip in range(n_phi):
                shift = 0.5 if (it % 2) else 0.0
                u = (ip + 0.5 + shift) / n_phi
                phi = phi0 + u * (phi1 - phi0)
                if phi > phi1 or phi < phi0:
                    continue
                cpt = canopy_point(phi, t_val)
                dphi = canopy_point(phi + 0.01, t_val) - canopy_point(phi - 0.01, t_val)
                dt = canopy_point(phi, min(1.0, t_val + 0.04)) - canopy_point(phi, max(0.0, t_val - 0.04))
                if dphi.length < 1e-6 or dt.length < 1e-6:
                    continue
                e1 = dphi.normalized()
                e2 = dt.normalized()
                outer_v, inner_v = [], []
                for hk in range(6):
                    a = math.pi / 6.0 + hk * math.pi / 3.0
                    off = (math.cos(a) * e1 + math.sin(a) * e2) * hex_r
                    outer_v.append(bm.verts.new(cpt + off + mathutils.Vector((0, 0, 0.10))))
                    inner_v.append(bm.verts.new(cpt + off * 0.86 + mathutils.Vector((0, 0, 0.18))))
                _safe_face(bm, inner_v, 0)
                for hk in range(6):
                    k2 = (hk + 1) % 6
                    _safe_face(bm, (outer_v[hk], outer_v[k2], inner_v[k2], inner_v[hk]), 0)

    add_hex_canopy(0.12 * math.pi, 0.88 * math.pi)
    add_hex_canopy(1.12 * math.pi, 1.88 * math.pi)
    _commit(bm, mesh_roof, obj_roof, [azure])

    # --- 11. Stadium_Perimeter_Ponds (4 Peripheral Reflection Ponds) ---
    obj_ponds, mesh_ponds = _new_obj("Stadium_Perimeter_Ponds", col)
    bm = bmesh.new()
    for px, py, sx, sy in [(-54.0, -36.0, 12.0, 7.0), (54.0, 26.0, 11.0, 6.5), (-36.0, 48.0, 9.5, 6.0), (44.0, -46.0, 10.0, 6.5)]:
        add_bmesh_cube(bm, mathutils.Matrix.Translation((px, py, 0.06)) @ mathutils.Matrix.Diagonal((sx, sy, 0.10, 1.0)), mat_idx=0)
    _commit(bm, mesh_ponds, obj_ponds, [water])

    objs = [obj_track, obj_lanes, obj_pitch, obj_seats, obj_terr, obj_gardens, obj_ribs, obj_caps, obj_led, obj_roof, obj_ponds]
    print("  ✓ Building_MainStadium created successfully with 11 canonical subcomponents.")
    return finish_building(
        objs, center_loc,
        subdiv=[],
        bevel=["Concourses"],
        bevel_width=0.16,
    )


# ==============================================================================
# 2. Building_WarmupStadium — Aerodynamic C-Wing Cantilever Arena
# ==============================================================================
def build_warmup_stadium(mats, center_loc=(0.0, -150.0, 0.0)):
    col = get_or_create_collection("Building_WarmupStadium")
    get_or_create_collection("Building_Warmup_Stadium")

    white = _M(mats, "MAT_Concrete_White")
    tartan = _M(mats, "MAT_Tartan_Mondo", "MAT_Tartan_Track")
    grass = _M(mats, "MAT_Grass_Lawn", "MAT_Grass_Park")
    foliage = _M(mats, "MAT_Foliage_Green", "MAT_Foliage")
    lane = _M(mats, "MAT_White_Marking", "MAT_Lane_White")
    titanium = _M(mats, "MAT_Titanium_Dark")
    slats = _M(mats, "MAT_Dark_Slats", "MAT_Titanium_Dark")
    cyan = _M(mats, "MAT_LED_Cyan", "MAT_Neon_Cyan")
    crowd = _M(mats, "MAT_Spectator_Crowd", "MAT_Crowd")
    wood = _M(mats, "MAT_Glulam_Timber", "MAT_Wood_Rib")
    azure = _M(mats, "MAT_Glass_Clear", "MAT_Glass_Azure")
    telemetry_screen = _M(mats, "MAT_Telemetry_Screen", "MAT_Titanium_Dark")

    # --- 1. Warmup_Track (Solid 8-Lane Mondo Tartan Sprint Surface) ---
    obj_track, mesh_track = _new_obj("Warmup_Track", col)
    bm = bmesh.new()
    lane_w = 1.22
    n_lanes = 8
    track_len = 110.0
    y0 = 16.0
    for i in range(n_lanes):
        y = y0 + i * lane_w + lane_w * 0.5
        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation((-4.0, y, 0.50)) @ mathutils.Matrix.Diagonal((track_len, lane_w - 0.04, 0.06, 1.0)),
            mat_idx=0,
        )
    # 180° Semicircular bend
    finish_x = -4.0 + track_len * 0.5
    R_inner = 16.0
    cx_c, cy_c = finish_x, y0 - R_inner
    segs = 24
    for i in range(n_lanes):
        rin = R_inner + i * lane_w + 0.02
        rout = R_inner + (i + 1) * lane_w - 0.02
        vi, vo = [], []
        for s in range(segs + 1):
            ang = 0.5 * math.pi - (s / segs) * math.pi
            vi.append(bm.verts.new((cx_c + rin * math.cos(ang), cy_c + rin * math.sin(ang), 0.50)))
            vo.append(bm.verts.new((cx_c + rout * math.cos(ang), cy_c + rout * math.sin(ang), 0.50)))
        for s in range(segs):
            _safe_face(bm, (vi[s], vi[s + 1], vo[s + 1], vo[s]), 0)
    # Infield grass
    add_bmesh_cube(
        bm,
        mathutils.Matrix.Translation((-8.0, 2.0, 0.49)) @ mathutils.Matrix.Diagonal((70.0, 22.0, 0.05, 1.0)),
        mat_idx=1,
    )
    _commit(bm, mesh_track, obj_track, [tartan, grass])

    # --- 2. Warmup_Lanes (Solid White Lane Boundary Markings) ---
    obj_lanes, mesh_lanes = _new_obj("Warmup_Lanes", col)
    bm = bmesh.new()
    for i in range(n_lanes + 1):
        y = y0 + i * lane_w
        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation((-4.0, y, 0.54)) @ mathutils.Matrix.Diagonal((track_len, 0.07, 0.015, 1.0)),
            mat_idx=0,
        )
    for i in range(n_lanes + 1):
        rline = R_inner + i * lane_w
        vl, vr = [], []
        for s in range(segs + 1):
            ang = 0.5 * math.pi - (s / segs) * math.pi
            vl.append(bm.verts.new((cx_c + (rline - 0.04) * math.cos(ang), cy_c + (rline - 0.04) * math.sin(ang), 0.53)))
            vr.append(bm.verts.new((cx_c + (rline + 0.04) * math.cos(ang), cy_c + (rline + 0.04) * math.sin(ang), 0.53)))
        for s in range(segs):
            _safe_face(bm, (vl[s], vl[s + 1], vr[s + 1], vr[s]), 0)
    _commit(bm, mesh_lanes, obj_lanes, [lane])

    # --- 3. Warmup_Bleachers (14-Tier Concrete Grandstand) ---
    obj_stand, mesh_stand = _new_obj("Warmup_Bleachers", col)
    bm = bmesh.new()
    for t in range(14):
        y = 8.5 - t * 1.15
        z_v = 0.55 + t * 0.62
        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation((0.0, y, z_v)) @ mathutils.Matrix.Diagonal((72.0, 1.15, 0.55, 1.0)),
            mat_idx=0,
        )
        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation((0.0, y + 0.15, z_v + 0.32)) @ mathutils.Matrix.Diagonal((70.0, 0.42, 0.10, 1.0)),
            mat_idx=1,
        )
    _commit(bm, mesh_stand, obj_stand, [white, crowd])

    # --- 4. Warmup_Wing_Canopy (Aerodynamic C-Wing Cantilever Roof & 28 Louvers) ---
    obj_canopy, mesh_canopy = _new_obj("Warmup_Wing_Canopy", col)
    bm = bmesh.new()
    key_stations = [
        (-20.0, 2.4, 2.20), (-19.2, 6.2, 1.70), (-18.0, 10.4, 1.05),
        (-16.0, 13.6, 0.55), (-10.0, 14.8, 0.70), (-2.0, 15.2, 1.05),
        (8.0, 14.6, 1.45), (18.0, 13.2, 1.90), (26.0, 11.4, 2.35),
        (33.0, 9.4, 2.60), (38.5, 7.4, 2.20), (41.5, 5.6, 1.40),
    ]
    stations = []
    for i in range(len(key_stations) - 1):
        a, b = key_stations[i], key_stations[i + 1]
        steps = 3
        for s in range(steps):
            t_s = s / steps
            stations.append((a[0] + (b[0] - a[0]) * t_s, a[1] + (b[1] - a[1]) * t_s, a[2] + (b[2] - a[2]) * t_s))
    stations.append(key_stations[-1])
    half_len = 36.0
    nprof = len(stations)
    top_l, top_r, bot_l, bot_r = [], [], [], []
    underside = []
    for py, pz, th in stations:
        ht, hb = pz + th * 0.45, pz - th * 0.55
        span = half_len * (0.78 + 0.22 * min(1.0, (py + 20.0) / 50.0))
        top_l.append(bm.verts.new((-span, py, ht)))
        top_r.append(bm.verts.new((span, py, ht)))
        bot_l.append(bm.verts.new((-span, py + 0.08, hb)))
        bot_r.append(bm.verts.new((span, py + 0.08, hb)))
        underside.append((py, hb, span))
    for i in range(nprof - 1):
        _safe_face(bm, (top_l[i], top_r[i], top_r[i + 1], top_l[i + 1]), 0)
        _safe_face(bm, (bot_r[i], bot_l[i], bot_l[i + 1], bot_r[i + 1]), 1)
        _safe_face(bm, (top_l[i], top_l[i + 1], bot_l[i + 1], bot_l[i]), 0)
        _safe_face(bm, (top_r[i + 1], top_r[i], bot_r[i], bot_r[i + 1]), 0)
    _safe_face(bm, (top_l[0], bot_l[0], bot_r[0], top_r[0]), 0)
    _safe_face(bm, (top_r[-1], bot_r[-1], bot_l[-1], top_l[-1]), 0)
    # 28 Underside Acoustic Louvers
    for li in range(28):
        t_l = (li + 0.5) / 28.0
        idx = min(nprof - 2, int(t_l * (nprof - 1)))
        frac = t_l * (nprof - 1) - idx
        py = stations[idx][0] + frac * (stations[idx + 1][0] - stations[idx][0])
        hb = underside[idx][1] + frac * (underside[idx + 1][1] - underside[idx][1])
        span = underside[idx][2] + frac * (underside[idx + 1][2] - underside[idx][2])
        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation((0.0, py, hb + 0.16))
            @ mathutils.Matrix.Rotation(math.radians(-12.0), 4, "X")
            @ mathutils.Matrix.Diagonal((span * 1.85, 0.22, 0.55, 1.0)),
            mat_idx=1,
        )
    # Cyan neon lip
    add_bmesh_cube(
        bm,
        mathutils.Matrix.Translation((0.0, 41.6, 5.7)) @ mathutils.Matrix.Diagonal((70.0, 0.22, 0.16, 1.0)),
        mat_idx=2,
    )
    _commit(bm, mesh_canopy, obj_canopy, [titanium, slats, cyan])

    # --- 5. Warmup_Telemetry_Totems (9.5m Digital Timing Totems) ---
    obj_totems, mesh_totems = _new_obj("Warmup_Telemetry_Totems", col)
    bm = bmesh.new()
    for tx in (46.0, 53.2):
        add_bmesh_cube(bm, mathutils.Matrix.Translation((tx, 28.0, 5.6)) @ mathutils.Matrix.Diagonal((1.55, 0.55, 11.0, 1.0)), mat_idx=0)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((tx, 27.62, 6.8)) @ mathutils.Matrix.Diagonal((1.28, 0.10, 7.4, 1.0)), mat_idx=1)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((tx - 0.80, 28.0, 6.6)) @ mathutils.Matrix.Diagonal((0.08, 0.58, 8.4, 1.0)), mat_idx=2)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((tx + 0.80, 28.0, 6.6)) @ mathutils.Matrix.Diagonal((0.08, 0.58, 8.4, 1.0)), mat_idx=2)
    _commit(bm, mesh_totems, obj_totems, [titanium, telemetry_screen, cyan])

    # --- 6. Warmup_Telemetry_Glow (3D Extruded Readouts) ---
    txt_glow = add_text_mesh(col, "Warmup_Telemetry_Glow", "TIME 10.15s", (46.0, 27.28, 8.8), (math.radians(90), 0, 0), size=0.72, extrude=0.10, material=cyan)

    # --- 7. Warmup_Athlete_Pavilion (Athlete Support Pavilion) ---
    obj_pav, mesh_pav = _new_obj("Warmup_Athlete_Pavilion", col)
    bm = bmesh.new()
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-28.0, -18.0, 3.0)) @ mathutils.Matrix.Diagonal((28.0, 16.0, 5.6, 1.0)), mat_idx=0)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-28.0, -9.9, 2.6)) @ mathutils.Matrix.Diagonal((24.0, 0.18, 3.8, 1.0)), mat_idx=1)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-28.0, -25.9, 3.0)) @ mathutils.Matrix.Diagonal((26.0, 0.14, 4.6, 1.0)), mat_idx=2)
    _commit(bm, mesh_pav, obj_pav, [white, azure, wood])

    # --- 8. Warmup_Living_Roof (Sedum Green Roof with Succulent Clusters) ---
    obj_roof, mesh_roof = _new_obj("Warmup_Living_Roof", col)
    bm = bmesh.new()
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-28.0, -18.0, 5.95)) @ mathutils.Matrix.Diagonal((29.2, 17.2, 0.42, 1.0)), mat_idx=0)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-28.0, -18.0, 6.22)) @ mathutils.Matrix.Diagonal((28.4, 16.4, 0.18, 1.0)), mat_idx=0)
    for px in range(-4, 5):
        for py in range(-2, 3):
            if (px + py) % 2 == 0:
                add_foliage_cluster(bm, -28.0 + px * 2.6, -18.0 + py * 2.4, 6.42, scale=0.55, plant_idx=0)
    _commit(bm, mesh_roof, obj_roof, [foliage])

    objs = [obj_track, obj_lanes, obj_stand, obj_canopy, obj_totems, txt_glow, obj_pav, obj_roof]
    print("  ✓ Building_WarmupStadium created successfully with 8 canonical subcomponents.")
    return finish_building(
        objs, center_loc,
        subdiv=["Wing_Canopy"],
        bevel=["Athlete_Pavilion", "Bleachers", "Telemetry_Totems"],
        bevel_width=0.10,
    )


# ==============================================================================
# 3. Building_Lab — Biomotion Institute (Monocoque Shell + Geodesic Dome + Skybridge)
# ==============================================================================
def _fuselage_loft(bm, origin, length, width, height, segs_l=36, segs_c=24, mat_idx=0, yaw=0.0):
    ox, oy, oz = origin
    rings = []
    rot = mathutils.Matrix.Rotation(yaw, 4, "Z")
    ny, nz = 3.6, 4.2
    p, q = 6.0, 0.35
    for i in range(segs_l + 1):
        u = (i / segs_l) * 2.0 - 1.0
        taper = (1.0 - abs(u) ** p) ** q
        x = u * (length * 0.5)
        ring = []
        for j in range(segs_c):
            theta = 2.0 * math.pi * j / segs_c
            sin_t = math.sin(theta)
            cos_t = math.cos(theta)
            sgn_y = math.copysign(1.0, sin_t)
            sgn_z = math.copysign(1.0, cos_t)
            y_unit = sgn_y * (abs(sin_t) ** (2.0 / ny))
            z_unit = sgn_z * (abs(cos_t) ** (2.0 / nz))
            local_p = mathutils.Vector((
                x,
                y_unit * (width * 0.5) * taper,
                z_unit * (height * 0.5) * taper
            ))
            world_p = rot @ local_p
            ring.append(bm.verts.new((ox + world_p.x, oy + world_p.y, oz + world_p.z)))
        rings.append(ring)
    for i in range(segs_l):
        for j in range(segs_c):
            j2 = (j + 1) % segs_c
            _safe_face(bm, (rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j]), mat_idx)
    _safe_face(bm, rings[0][::-1], mat_idx)
    _safe_face(bm, rings[-1], mat_idx)


def add_solid_geodesic_dome(bm, center, radius, subdiv=2, strut_radius=0.09, glass_mat=0, frame_mat=1):
    cx, cy, cz = center
    t = (1.0 + math.sqrt(5.0)) / 2.0
    base_verts = [
        mathutils.Vector((-1,  t,  0)).normalized(), mathutils.Vector(( 1,  t,  0)).normalized(),
        mathutils.Vector((-1, -t,  0)).normalized(), mathutils.Vector(( 1, -t,  0)).normalized(),
        mathutils.Vector(( 0, -1,  t)).normalized(), mathutils.Vector(( 0,  1,  t)).normalized(),
        mathutils.Vector(( 0, -1, -t)).normalized(), mathutils.Vector(( 0,  1, -t)).normalized(),
        mathutils.Vector(( t,  0, -1)).normalized(), mathutils.Vector(( t,  0,  1)).normalized(),
        mathutils.Vector((-t,  0, -1)).normalized(), mathutils.Vector((-t,  0,  1)).normalized(),
    ]
    base_triangles = [
        (0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11),
        (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
        (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9),
        (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1),
    ]
    points = list(base_verts)
    triangles = list(base_triangles)
    cache = {}

    def midpoint(i1, i2):
        key = tuple(sorted((i1, i2)))
        if key in cache:
            return cache[key]
        mid = (points[i1] + points[i2]).normalized()
        idx = len(points)
        points.append(mid)
        cache[key] = idx
        return idx

    for _ in range(subdiv):
        new_triangles = []
        for v0, v1, v2 in triangles:
            a = midpoint(v0, v1)
            b = midpoint(v1, v2)
            c = midpoint(v2, v0)
            new_triangles.extend([(v0, a, c), (v1, b, a), (v2, c, b), (a, b, c)])
        triangles = new_triangles

    edges_set = set()
    for v0, v1, v2 in triangles:
        p0, p1, p2 = points[v0], points[v1], points[v2]
        if p0.z >= -0.05 or p1.z >= -0.05 or p2.z >= -0.05:
            w0 = mathutils.Vector((cx + p0.x * radius, cy + p0.y * radius, cz + max(0.0, p0.z) * radius))
            w1 = mathutils.Vector((cx + p1.x * radius, cy + p1.y * radius, cz + max(0.0, p1.z) * radius))
            w2 = mathutils.Vector((cx + p2.x * radius, cy + p2.y * radius, cz + max(0.0, p2.z) * radius))
            gv0 = bm.verts.new(w0)
            gv1 = bm.verts.new(w1)
            gv2 = bm.verts.new(w2)
            _safe_face(bm, (gv0, gv1, gv2), glass_mat)
            edges_set.add(tuple(sorted((v0, v1))))
            edges_set.add(tuple(sorted((v1, v2))))
            edges_set.add(tuple(sorted((v2, v0))))

    for i1, i2 in edges_set:
        p1, p2 = points[i1], points[i2]
        if p1.z < -0.05 and p2.z < -0.05:
            continue
        w1 = mathutils.Vector((cx + p1.x * radius, cy + p1.y * radius, cz + max(0.0, p1.z) * radius))
        w2 = mathutils.Vector((cx + p2.x * radius, cy + p2.y * radius, cz + max(0.0, p2.z) * radius))
        delta = w2 - w1
        if delta.length < 1e-5:
            continue
        axis = delta.normalized()
        up = mathutils.Vector((0, 0, 1)) if abs(axis.z) < 0.9 else mathutils.Vector((1, 0, 0))
        perp1 = axis.cross(up).normalized() * strut_radius
        perp2 = axis.cross(perp1).normalized() * strut_radius
        r1, r2 = [], []
        for k in range(6):
            ang = 2.0 * math.pi * k / 6
            off = perp1 * math.cos(ang) + perp2 * math.sin(ang)
            r1.append(bm.verts.new(w1 + off))
            r2.append(bm.verts.new(w2 + off))
        for k in range(6):
            k2 = (k + 1) % 6
            _safe_face(bm, (r1[k], r1[k2], r2[k2], r2[k]), frame_mat)


def build_futuristic_lab(mats, center_loc=(0.0, 150.0, 0.0)):
    col = get_or_create_collection("Building_Lab")
    get_or_create_collection("Building_Biotech_Lab")

    white = _M(mats, "MAT_Concrete_White")
    titanium = _M(mats, "MAT_Titanium_Dark")
    slats = _M(mats, "MAT_Dark_Slats", "MAT_Titanium_Dark")
    azure = _M(mats, "MAT_ETFE_Blue_Solar", "MAT_Glass_Azure")
    glass_clear = _M(mats, "MAT_Glass_Clear")
    cyan = _M(mats, "MAT_LED_Cyan", "MAT_Neon_Cyan")

    # --- 1. Lab_Body_Shell (Aerodynamic Monocoque Fuselage) ---
    obj_shell, mesh_shell = _new_obj("Lab_Body_Shell", col)
    bm = bmesh.new()
    _fuselage_loft(bm, origin=(-22.0, 1.5, 7.2), length=48.0, width=19.5, height=12.8, mat_idx=0, yaw=math.radians(6.0))
    _fuselage_loft(bm, origin=(22.5, -2.0, 6.4), length=42.0, width=17.0, height=11.2, mat_idx=0, yaw=math.radians(-8.0))
    add_bmesh_cylinder(bm, 8.5, 6.4, 32, True, mathutils.Matrix.Translation((0.0, 0.5, 3.4)), mat_idx=0)
    _commit(bm, mesh_shell, obj_shell, [white])

    # --- 2. Lab_Louvers (Horizontal Sunshade Slats) ---
    obj_louvers, mesh_louvers = _new_obj("Lab_Louvers", col)
    bm = bmesh.new()
    for wing, nfin, z0, z1, y_face, length, yaw in [
        ((-22.0, 1.5), 10, 3.4, 12.0, 9.4, 38.0, math.radians(6.0)),
        ((22.5, -2.0), 9, 3.0, 10.6, 8.0, 32.0, math.radians(-8.0)),
    ]:
        for k in range(nfin):
            z_v = z0 + (z1 - z0) * (k / max(1, nfin - 1))
            for side in (1.0, -1.0):
                loc = mathutils.Vector((wing[0], wing[1] + side * y_face, z_v))
                add_bmesh_cube(
                    bm,
                    mathutils.Matrix.Translation(loc)
                    @ mathutils.Matrix.Rotation(yaw, 4, "Z")
                    @ mathutils.Matrix.Diagonal((length, 0.22, 0.16, 1.0)),
                    mat_idx=0,
                )
    _commit(bm, mesh_louvers, obj_louvers, [slats])

    # --- 3. Lab_Cyan_Signage (3D Cyan Channel Lettering) ---
    obj_sign = add_text_mesh(
        col, "Lab_Cyan_Signage", "BIOMOTION INSTITUTE",
        (-22.0, -10.4, 5.4), (math.radians(90), 0.0, 0.0),
        size=2.35, extrude=0.18, material=cyan,
    )

    # --- 4. Lab_Geodesic_Dome (Central Transparent Glass Dome) ---
    obj_dome, mesh_dome = _new_obj("Lab_Geodesic_Dome", col)
    bm = bmesh.new()
    add_solid_geodesic_dome(bm, center=(0.0, 0.6, 12.8), radius=8.8, subdiv=2, strut_radius=0.09, glass_mat=0, frame_mat=0)
    _commit(bm, mesh_dome, obj_dome, [azure])

    # --- 5. Lab_Dome_Frame (Solid 3D Structural Frame Lattice) ---
    obj_frame, mesh_frame = _new_obj("Lab_Dome_Frame", col)
    bm = bmesh.new()
    # Structural rings and rib tubes
    for r_h in [2.2, 4.4, 6.6, 8.0]:
        r_rad = math.sqrt(max(0.1, 8.8**2 - (r_h)**2))
        add_torus(bm, major=r_rad, minor=0.10, matrix=mathutils.Matrix.Translation((0.0, 0.6, 12.8 + r_h)), mat_idx=0)
    for k in range(12):
        ang = 2.0 * math.pi * k / 12
        pts = []
        for s in range(10):
            th = (math.pi * 0.5) * (s / 9.0)
            pts.append(mathutils.Vector((0.0 + 8.8 * math.cos(th) * math.cos(ang), 0.6 + 8.8 * math.cos(th) * math.sin(ang), 12.8 + 8.8 * math.sin(th))))
        sweep_ellipse(bm, pts, rx=0.10, ry=0.10, mat_idx=0, segs=6)
    _commit(bm, mesh_frame, obj_frame, [titanium])

    # --- 6. Lab_Skybridge_Glass (Enclosed Tubular Skybridge Glazing) ---
    obj_b_glass, mesh_b_glass = _new_obj("Lab_Skybridge_Glass", col)
    bm = bmesh.new()
    x0, x1, yb, zdeck = 24.0, 58.0, 10.0, 8.6
    xm = 0.5 * (x0 + x1)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((xm, yb - 2.15, 9.9)) @ mathutils.Matrix.Diagonal((x1 - x0 - 0.6, 0.10, 2.2, 1.0)), mat_idx=0)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((xm, yb + 2.15, 9.9)) @ mathutils.Matrix.Diagonal((x1 - x0 - 0.6, 0.10, 2.2, 1.0)), mat_idx=0)
    _commit(bm, mesh_b_glass, obj_b_glass, [glass_clear])

    # --- 7. Lab_Skybridge_Trusses (Warren Space-Frame Truss & Y-Pylon) ---
    obj_b_truss, mesh_b_truss = _new_obj("Lab_Skybridge_Trusses", col)
    bm = bmesh.new()
    add_bmesh_cube(bm, mathutils.Matrix.Translation((xm, yb, zdeck)) @ mathutils.Matrix.Diagonal((x1 - x0, 4.2, 0.42, 1.0)), mat_idx=0)
    add_bmesh_cube(bm, mathutils.Matrix.Translation((xm, yb, 11.1)) @ mathutils.Matrix.Diagonal((x1 - x0, 0.22, 0.22, 1.0)), mat_idx=1)
    for side in (-1.7, 1.7):
        sweep_rect(bm, [mathutils.Vector((x0, yb + side, 8.8)), mathutils.Vector((x1, yb + side, 8.8))], 0.22, 0.22, mat_idx=1)
        sweep_rect(bm, [mathutils.Vector((x0, yb, 11.2)), mathutils.Vector((x1, yb, 11.2))], 0.20, 0.20, mat_idx=1)
        n_diag = 10
        for t_d in range(n_diag):
            xa = x0 + 1.2 + t_d * ((x1 - x0 - 2.4) / n_diag)
            sweep_rect(bm, [mathutils.Vector((xa, yb + side, 8.8)), mathutils.Vector((xa + 1.6, yb, 11.1))], 0.14, 0.14, mat_idx=1)
            sweep_rect(bm, [mathutils.Vector((xa + 1.6, yb + side, 8.8)), mathutils.Vector((xa, yb, 11.1))], 0.14, 0.14, mat_idx=1)
    # Concrete Y-Pylon
    sweep_rect(bm, [mathutils.Vector((41.0, yb, 0.15)), mathutils.Vector((41.0, yb, 5.8))], 2.2, 1.4, 0)
    sweep_rect(bm, [mathutils.Vector((41.0, yb, 5.8)), mathutils.Vector((32.0, yb, 8.7))], 1.05, 0.7, 0)
    sweep_rect(bm, [mathutils.Vector((41.0, yb, 5.8)), mathutils.Vector((50.0, yb, 8.7))], 1.05, 0.7, 0)
    _commit(bm, mesh_b_truss, obj_b_truss, [white, titanium])

    # --- 8. Lab_Storefront_Glass (Ground Floor Curtain Wall) ---
    obj_store, mesh_store = _new_obj("Lab_Storefront_Glass", col)
    bm = bmesh.new()
    add_bmesh_cylinder(bm, 7.6, 5.2, 32, True, mathutils.Matrix.Translation((0.0, 0.5, 3.6)), mat_idx=0)
    _commit(bm, mesh_store, obj_store, [glass_clear])

    objs = [obj_shell, obj_louvers, obj_sign, obj_dome, obj_frame, obj_b_glass, obj_b_truss, obj_store]
    print("  ✓ Building_Lab created successfully with 8 canonical subcomponents.")
    return finish_building(
        objs, center_loc,
        subdiv=["Body_Shell"],
        bevel=["Skybridge_Trusses"],
        bevel_width=0.12,
    )


# ==============================================================================
# 4. Building_Museum — Semicircular Fluted Colonnade & Golden Rotunda Dome
# ==============================================================================
def build_olympic_museum(mats, center_loc=(-150.0, 0.0, 0.0)):
    col = get_or_create_collection("Building_Museum")
    get_or_create_collection("Building_Olympic_Museum")

    white = _M(mats, "MAT_Concrete_White")
    marble = _M(mats, "MAT_Marble_Polished", "MAT_Concrete_White")
    gold = _M(mats, "MAT_Gold_Dome", "MAT_Glass_Gold")
    amber = _M(mats, "MAT_LED_Amber", "MAT_Neon_Amber")
    azure = _M(mats, "MAT_ETFE_Blue_Solar", "MAT_Glass_Azure")
    paver = _M(mats, "MAT_Paver_Plaza")
    water = _M(mats, "MAT_Water_Pool")
    cypress_mat = _M(mats, "MAT_Foliage_Cypress", "MAT_Foliage_Green")
    wood = _M(mats, "MAT_Glulam_Timber", "MAT_Wood_Rib")

    # --- 1. Museum_Colonnade (9 Grand Fluted Arches per Wing, 18 Bays Total) ---
    obj_col, mesh_col = _new_obj("Museum_Colonnade", col)
    bm = bmesh.new()
    R_IN, R_OUT = 28.5, 38.2
    z0, z_spring, z_top = 0.55, 11.5, 19.5
    total_bays = 18
    total_sweep_deg = 260.0
    half_sweep = math.radians(total_sweep_deg * 0.5)
    ang_start = math.radians(180.0) - half_sweep
    ang_end = math.radians(180.0) + half_sweep

    def wing_pt(ang, r):
        return mathutils.Vector((math.cos(ang) * r - 2.0, math.sin(ang) * r, 0.0))

    n_arch = 12
    for bay in range(total_bays):
        a0 = ang_start + (ang_end - ang_start) * (bay / total_bays)
        a1 = ang_start + (ang_end - ang_start) * ((bay + 1) / total_bays)
        amid = 0.5 * (a0 + a1)
        pL = wing_pt(a0, R_IN)
        pR = wing_pt(a1, R_IN)
        pLo = wing_pt(a0, R_OUT)
        pRo = wing_pt(a1, R_OUT)
        bay_w_in = (pR - pL).length
        bay_w_out = (pRo - pLo).length
        r_arch_in = bay_w_in * 0.46
        r_arch_out = bay_w_out * 0.46
        mid_in = (pL + pR) * 0.5
        mid_out = (pLo + pRo) * 0.5
        tan_in = (pR - pL).normalized()
        tan_out = (pRo - pLo).normalized()

        pier_h = z_spring - z0
        for p_col in (pL, pR, pLo, pRo):
            add_bmesh_cube(
                bm,
                mathutils.Matrix.Translation((p_col.x, p_col.y, z0 + pier_h * 0.5))
                @ mathutils.Matrix.Rotation(amid, 4, "Z")
                @ mathutils.Matrix.Diagonal((1.65, 1.45, pier_h, 1.0)),
                mat_idx=0,
            )
        for pa, pb in ((pL, pLo), (pR, pRo)):
            pc = 0.5 * (pa + pb)
            add_bmesh_cube(
                bm,
                mathutils.Matrix.Translation((pc.x, pc.y, z0 + pier_h * 0.5))
                @ mathutils.Matrix.Rotation(amid, 4, "Z")
                @ mathutils.Matrix.Diagonal((R_OUT - R_IN + 0.2, 1.45, pier_h, 1.0)),
                mat_idx=0,
            )

        arch_in, arch_out = [], []
        for k in range(n_arch + 1):
            th = math.pi * k / n_arch
            loc_in = mid_in + tan_in * (r_arch_in * math.cos(th)) + mathutils.Vector((0, 0, z_spring + r_arch_in * math.sin(th)))
            loc_out = mid_out + tan_out * (r_arch_out * math.cos(th)) + mathutils.Vector((0, 0, z_spring + r_arch_out * math.sin(th)))
            arch_in.append(bm.verts.new(loc_in))
            arch_out.append(bm.verts.new(loc_out))
        for k in range(n_arch):
            _safe_face(bm, (arch_in[k], arch_in[k + 1], arch_out[k + 1], arch_out[k]), 0)

        top_in_0 = bm.verts.new((pL.x, pL.y, z_top))
        top_in_1 = bm.verts.new((pR.x, pR.y, z_top))
        top_out_0 = bm.verts.new((pLo.x, pLo.y, z_top))
        top_out_1 = bm.verts.new((pRo.x, pRo.y, z_top))
        for k in range(n_arch):
            t0 = k / n_arch
            t1 = (k + 1) / n_arch
            ti0 = top_in_0.co * (1.0 - t0) + top_in_1.co * t0
            ti1 = top_in_0.co * (1.0 - t1) + top_in_1.co * t1
            vin0 = bm.verts.new(ti0)
            vin1 = bm.verts.new(ti1)
            _safe_face(bm, (arch_in[k], vin0, vin1, arch_in[k + 1]), 0)
            to0 = top_out_0.co * (1.0 - t0) + top_out_1.co * t0
            to1 = top_out_0.co * (1.0 - t1) + top_out_1.co * t1
            vout0 = bm.verts.new(to0)
            vout1 = bm.verts.new(to1)
            _safe_face(bm, (arch_out[k + 1], vout1, vout0, arch_out[k]), 0)
            _safe_face(bm, (vin0, vout0, vout1, vin1), 0)

        add_bmesh_cube(
            bm,
            mathutils.Matrix.Translation(((mid_in.x + mid_out.x) * 0.5, (mid_in.y + mid_out.y) * 0.5, z_top + 0.35))
            @ mathutils.Matrix.Rotation(amid, 4, "Z")
            @ mathutils.Matrix.Diagonal((R_OUT - R_IN + 1.6, bay_w_in + 0.8, 0.95, 1.0)),
            mat_idx=0,
        )

    _commit(bm, mesh_col, obj_col, [marble])

    # --- 2. Museum_Golden_Dome (Glowing Golden Geodesic Rotunda Dome) ---
    obj_dome, mesh_dome = _new_obj("Museum_Golden_Dome", col)
    bm = bmesh.new()
    add_bmesh_cylinder(bm, radius=15.8, depth=3.6, segments=48, cap_ends=True, matrix=mathutils.Matrix.Translation((-2.0, 0.0, 12.8)), mat_idx=1)
    add_solid_geodesic_dome(bm, center=(-2.0, 0.0, 14.5), radius=15.6, subdiv=2, strut_radius=0.11, glass_mat=0, frame_mat=0)
    add_bmesh_icosphere(bm, subdivisions=2, radius=13.8, matrix=mathutils.Matrix.Translation((-2.0, 0.0, 14.5)) @ mathutils.Matrix.Diagonal((1.0, 1.0, 0.75, 1.0)), mat_idx=2)
    _commit(bm, mesh_dome, obj_dome, [gold, marble, amber])

    # --- 3. Museum_Grand_Stairs (22-Step White Marble Monumental Staircase) ---
    obj_st, mesh_st = _new_obj("Museum_Grand_Stairs", col)
    bm = bmesh.new()
    n_steps = 22
    for s in range(n_steps):
        t_s = s / (n_steps - 1)
        x = 22.0 - t_s * 14.0
        z_s = t_s * 4.73
        w_s = 22.0 + (1.0 - t_s) * 12.0
        add_bmesh_cube(bm, mathutils.Matrix.Translation((x, 0.0, z_s + 0.11)) @ mathutils.Matrix.Diagonal((0.65, w_s, 0.22, 1.0)), mat_idx=0)
    _commit(bm, mesh_st, obj_st, [marble])

    # --- 4. Museum_Olympic_Rings (5 Interlocking 3D Golden Olympic Rings Relief) ---
    obj_rings, mesh_rings = _new_obj("Museum_Olympic_Rings", col)
    bm = bmesh.new()
    ring_specs = [
        (-3.8, 0.0, 12.8), (0.0, 0.0, 12.8), (3.8, 0.0, 12.8),
        (-1.9, 0.0, 10.9), (1.9, 0.0, 10.9),
    ]
    for rx, ry, rz in ring_specs:
        rot_m = mathutils.Matrix.Translation((14.8, rx, rz)) @ mathutils.Matrix.Rotation(math.radians(90), 4, "Y")
        add_torus(bm, major=1.85, minor=0.18, matrix=rot_m, mat_idx=0, major_seg=28, minor_seg=10)
    _commit(bm, mesh_rings, obj_rings, [gold])

    # --- 5. Museum_Vertical_LEDs (Warm Amber Cove Lighting Channels) ---
    obj_leds, mesh_leds = _new_obj("Museum_Vertical_LEDs", col)
    bm = bmesh.new()
    led_pts = []
    for i in range(48):
        a = ang_start + (ang_end - ang_start) * i / 47.0
        p = wing_pt(a, 0.5 * (R_IN + R_OUT))
        led_pts.append(mathutils.Vector((p.x, p.y, z_top + 0.22)))
    sweep_ellipse(bm, led_pts, rx=0.18, ry=0.10, mat_idx=0, segs=6)
    _commit(bm, mesh_leds, obj_leds, [amber])

    # --- 6. Museum_Reflecting_Pool (Symmetrical Twin Mirror Reflection Pools) ---
    obj_pool, mesh_pool = _new_obj("Museum_Reflecting_Pool", col)
    bm = bmesh.new()
    add_bmesh_cube(bm, mathutils.Matrix.Translation((-4.0, 0.0, 0.11)) @ mathutils.Matrix.Diagonal((52.0, 64.0, 0.22, 1.0)), mat_idx=2)
    for py_sign in (+1, -1):
        py_c = py_sign * 18.0
        add_bmesh_cube(bm, mathutils.Matrix.Translation((22.0, py_c, 0.08)) @ mathutils.Matrix.Diagonal((38.0, 16.0, 0.16, 1.0)), mat_idx=0)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((22.0, py_c + py_sign * 8.4, 0.15)) @ mathutils.Matrix.Diagonal((38.8, 0.60, 0.30, 1.0)), mat_idx=2)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((22.0, py_c - py_sign * 8.4, 0.15)) @ mathutils.Matrix.Diagonal((38.8, 0.60, 0.30, 1.0)), mat_idx=2)
        add_bmesh_cube(bm, mathutils.Matrix.Translation((41.4, py_c, 0.15)) @ mathutils.Matrix.Diagonal((0.60, 17.4, 0.30, 1.0)), mat_idx=2)
        for f_i in range(5):
            fx = 8.0 + f_i * 6.5
            add_bmesh_cylinder(bm, radius=0.18, depth=0.30, segments=12, cap_ends=True, matrix=mathutils.Matrix.Translation((fx, py_c, 0.20)), mat_idx=2)
    _commit(bm, mesh_pool, obj_pool, [water, azure, marble])

    # --- 7. Museum_Cypress_Trees (Italian Cypress Grove Flanking Promenade) ---
    obj_cyp, mesh_cyp = _new_obj("Museum_Cypress_Trees", col)
    bm = bmesh.new()
    for i in range(14):
        x = 40.0 - i * 3.2
        add_cypress(bm, x, 24.5, 0.00, height=9.8 + (i % 4) * 0.65, trunk_idx=1, leaf_idx=0)
        add_cypress(bm, x, -24.5, 0.00, height=9.6 + ((i + 2) % 4) * 0.65, trunk_idx=1, leaf_idx=0)
    _commit(bm, mesh_cyp, obj_cyp, [cypress_mat, wood])

    objs = [obj_col, obj_dome, obj_st, obj_rings, obj_leds, obj_pool, obj_cyp]
    print("  ✓ Building_Museum created successfully with 7 canonical subcomponents.")
    return finish_building(
        objs, center_loc,
        subdiv=["Colonnade", "Golden_Dome"],
        bevel=["Grand_Stairs", "Reflecting_Pool"],
        bevel_width=0.16,
    )


# ==============================================================================
# 5. Building_Mall — Adidas Innovation Hub (Organic Ribbons & Cantilever)
# ==============================================================================
def build_shopping_mall(mats, center_loc=(150.0, 0.0, 0.0)):
    col = get_or_create_collection("Building_Mall")
    get_or_create_collection("Building_Shopping_Mall")

    white = _M(mats, "MAT_Concrete_White")
    glass = _M(mats, "MAT_Glass_Clear", "MAT_Glass_Azure")
    amber = _M(mats, "MAT_LED_Amber", "MAT_Neon_Amber")
    warm = _M(mats, "MAT_Glass_Warm_Lit", "MAT_Warm_Interior")
    cyan = _M(mats, "MAT_LED_Cyan", "MAT_Neon_Cyan")
    titanium = _M(mats, "MAT_Titanium_Dark")
    wood = _M(mats, "MAT_Glulam_Timber", "MAT_Wood_Rib")

    # --- 1. Mall_Cantilever_Slabs (4 Organic Sweeping Ribbon Floor Slabs) ---
    obj_slabs, mesh_slabs = _new_obj("Mall_Cantilever_Slabs", col)
    bm = bmesh.new()
    slab_levels = [
        (0.00, 0.50, 29.0, 1.15, 0.85, 0.12, 0.18, -0.4),
        (5.20, 0.60, 26.0, 1.10, 0.88, 0.16, 0.22, -0.3),
        (10.20, 0.55, 22.5, 1.05, 0.90, 0.20, 0.25, 0.1),
        (15.40, 0.50, 18.0, 1.00, 0.95, 0.10, 0.15, 0.0),
    ]
    n_pts = 48
    for z_base, z_th, r0, sx, sy, a1, a2, phi in slab_levels:
        v_top, v_bot = [], []
        for i in range(n_pts):
            theta = (i / n_pts) * 2.0 * math.pi
            r = r0 * (1.0 + a1 * math.cos(theta) + a2 * math.sin(2.0 * theta + phi))
            x = sx * r * math.cos(theta)
            y = sy * r * math.sin(theta)
            v_top.append(bm.verts.new((x, y, z_base + z_th)))
            v_bot.append(bm.verts.new((x, y, z_base)))
        bm.verts.ensure_lookup_table()
        _safe_face(bm, v_top, 0)
        _safe_face(bm, v_bot[::-1], 0)
        for i in range(n_pts):
            i_next = (i + 1) % n_pts
            _safe_face(bm, (v_bot[i], v_bot[i_next], v_top[i_next], v_top[i]), 0)

    # 14m Forward Cantilever Entrance Canopy
    p0 = mathutils.Vector((-2.0, -16.0, 7.8))
    p1 = mathutils.Vector((-1.0, -21.0, 8.4))
    p2 = mathutils.Vector((0.5, -26.5, 7.2))
    p3 = mathutils.Vector((2.0, -30.0, 6.2))
    n_can_segs = 16
    can_top_l, can_top_r, can_bot_l, can_bot_r = [], [], [], []
    for i in range(n_can_segs):
        u = i / (n_can_segs - 1)
        c = cubic_bezier(p0, p1, p2, p3, u)
        w = 11.0 - 3.5 * u + 1.2 * math.sin(math.pi * u)
        thick = 1.45 * math.pow(1.0 - 0.78 * u, 0.8)
        can_top_l.append(bm.verts.new((c.x - w, c.y, c.z)))
        can_top_r.append(bm.verts.new((c.x + w, c.y, c.z)))
        can_bot_l.append(bm.verts.new((c.x - w, c.y, c.z - thick)))
        can_bot_r.append(bm.verts.new((c.x + w, c.y, c.z - thick)))
    for i in range(n_can_segs - 1):
        _safe_face(bm, (can_top_l[i], can_top_r[i], can_top_r[i+1], can_top_l[i+1]), 0)
        _safe_face(bm, (can_bot_r[i], can_bot_l[i], can_bot_l[i+1], can_bot_r[i+1]), 0)
        _safe_face(bm, (can_top_l[i], can_top_l[i+1], can_bot_l[i+1], can_bot_l[i]), 0)
        _safe_face(bm, (can_top_r[i+1], can_top_r[i], can_bot_r[i], can_bot_r[i+1]), 0)
    _commit(bm, mesh_slabs, obj_slabs, [white])

    # --- 2. Mall_Atrium_Glass (Double-Height Glazed Curtain Walls) ---
    obj_glass, mesh_glass = _new_obj("Mall_Atrium_Glass", col)
    bm = bmesh.new()
    for z_base, z_top, r_glass, sx, sy, a1, a2, phi in [
        (0.30, 4.90, 27.5, 1.13, 0.83, 0.12, 0.18, -0.4),
        (5.50, 9.90, 24.5, 1.08, 0.86, 0.16, 0.22, -0.3),
        (10.50, 15.10, 21.0, 1.03, 0.88, 0.20, 0.25, 0.1),
    ]:
        n_pan = 36
        for i in range(n_pan):
            th0 = (i / n_pan) * 2.0 * math.pi
            th1 = ((i + 1) / n_pan) * 2.0 * math.pi
            r_0 = r_glass * (1.0 + a1 * math.cos(th0) + a2 * math.sin(2.0 * th0 + phi))
            r_1 = r_glass * (1.0 + a1 * math.cos(th1) + a2 * math.sin(2.0 * th1 + phi))
            x0, y0 = sx * r_0 * math.cos(th0), sy * r_0 * math.sin(th0)
            x1, y1 = sx * r_1 * math.cos(th1), sy * r_1 * math.sin(th1)
            v0 = bm.verts.new((x0, y0, z_base))
            v1 = bm.verts.new((x1, y1, z_base))
            v2 = bm.verts.new((x1, y1, z_top))
            v3 = bm.verts.new((x0, y0, z_top))
            _safe_face(bm, (v0, v1, v2, v3), 0)
    _commit(bm, mesh_glass, obj_glass, [glass])

    # --- 3. Mall_Amber_Cove (Recessed Amber Underside Coves & Boutique Interiors) ---
    obj_amber, mesh_amber = _new_obj("Mall_Amber_Cove", col)
    bm = bmesh.new()
    for z_base, z_th, r0, sx, sy, a1, a2, phi in slab_levels:
        v_cove_out, v_cove_in = [], []
        for i in range(n_pts):
            theta = (i / n_pts) * 2.0 * math.pi
            r = r0 * (1.0 + a1 * math.cos(theta) + a2 * math.sin(2.0 * theta + phi))
            v_cove_out.append(bm.verts.new((sx * r * math.cos(theta), sy * r * math.sin(theta), z_base + 0.05)))
            v_cove_in.append(bm.verts.new((sx * (r - 1.4) * math.cos(theta), sy * (r - 1.4) * math.sin(theta), z_base + 0.15)))
        for i in range(n_pts):
            i_next = (i + 1) % n_pts
            _safe_face(bm, (v_cove_out[i], v_cove_out[i_next], v_cove_in[i_next], v_cove_in[i]), 0)
    # Boutique illuminated interior displays
    for wx, wy in [(-12.0, -6.0), (14.0, -8.0), (-16.0, 8.0), (12.0, 10.0)]:
        add_bmesh_cube(bm, mathutils.Matrix.Translation((wx, wy, 2.2)) @ mathutils.Matrix.Diagonal((7.6, 0.45, 3.2, 1.0)), mat_idx=1)
    _commit(bm, mesh_amber, obj_amber, [amber, warm])

    # --- 4. Mall_Cyan_Edge (Perimeter Cyan Neon Ribbon Trims) ---
    obj_cyan, mesh_cyan = _new_obj("Mall_Cyan_Edge", col)
    bm = bmesh.new()
    for z_base, z_th, r0, sx, sy, a1, a2, phi in slab_levels:
        rim_pts = []
        for i in range(n_pts):
            theta = (i / n_pts) * 2.0 * math.pi
            r = r0 * (1.0 + a1 * math.cos(theta) + a2 * math.sin(2.0 * theta + phi))
            rim_pts.append(mathutils.Vector((sx * r * math.cos(theta), sy * r * math.sin(theta), z_base + z_th * 0.5)))
        rim_pts.append(rim_pts[0])
        sweep_ellipse(bm, rim_pts, rx=0.12, ry=0.08, mat_idx=0, segs=6)
    _commit(bm, mesh_cyan, obj_cyan, [cyan])

    # --- 5. Mall_Brand_Signs (3D Illuminated "ADIDAS INNOVATION HUB" Signage) ---
    obj_brand = add_text_mesh(
        col, "Mall_Brand_Signs", "ADIDAS INNOVATION HUB",
        (0.0, -19.2, 8.2), (math.radians(90), 0.0, 0.0),
        size=2.05, extrude=0.18, material=cyan,
    )

    objs = [obj_slabs, obj_glass, obj_amber, obj_cyan, obj_brand]
    print("  ✓ Building_Mall created successfully with 5 canonical subcomponents.")
    return finish_building(
        objs, center_loc,
        subdiv=["Cantilever_Slabs"],
        bevel=["Cantilever_Slabs"],
        bevel_width=0.20,
    )


# ==============================================================================
# Master Generator Routine
# ==============================================================================
def generate_all_modular_buildings(save_blend=False, blend_path=None):
    print("\n" + "=" * 80)
    print("      3D CAMPUS WORLD - 5 LANDMARK BUILDINGS PROCEDURAL GENERATOR")
    print("=" * 80)

    mats = setup_all_campus_materials()
    print(f"  ✓ Initialized {len(mats)} standard PBR materials.")

    b_stadium = build_main_stadium(mats, center_loc=(0.0, 0.0, 0.0))
    b_warmup = build_warmup_stadium(mats, center_loc=(0.0, -150.0, 0.0))
    b_lab = build_futuristic_lab(mats, center_loc=(0.0, 150.0, 0.0))
    b_mall = build_shopping_mall(mats, center_loc=(150.0, 0.0, 0.0))
    b_museum = build_olympic_museum(mats, center_loc=(-150.0, 0.0, 0.0))

    all_landmarks = {
        "Building_MainStadium": b_stadium,
        "Building_WarmupStadium": b_warmup,
        "Building_Lab": b_lab,
        "Building_Mall": b_mall,
        "Building_Museum": b_museum,
    }

    if save_blend:
        out_file = blend_path or os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "campus_master_scene.blend")
        bpy.ops.wm.save_as_mainfile(filepath=out_file)
        print(f"\n[SUCCESS] Saved all modular buildings to: {out_file}")

    print("\n" + "=" * 80)
    print("      ALL 5 LANDMARK BUILDINGS GENERATED SUCCESSFULLY")
    print("=" * 80 + "\n")
    return all_landmarks


if __name__ == "__main__":
    generate_all_modular_buildings(save_blend=False)
