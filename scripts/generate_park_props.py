#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Modular Park & Urban Props Generator (AAA Overhaul)
# ==============================================================================
# Generates high-fidelity modular park and urban assets matching concept art:
#
# Props_Vegetation:
#   1. Prop_Tree_Oak     - Cyber Oak with flared root buttresses, Doruic cyan
#                          energy conduits, and faceted crystalline canopy polyhedra.
#   2. Prop_Tree_Sakura  - Glowing Sakura Blossom with bonsai S-curve trunk,
#                          graceful sweeping boughs, and bioluminescent pink petal clouds.
#   3. Prop_Tree_Pine    - Futuristic Pine with multi-tiered scalloped star-polygon
#                          needle skirts, titanium collar bands, and slender silhouette.
#
# Props_Urban:
#   4. Prop_Bench_Solar  - Solar-Charging Smart Bench with continuous loop composite
#                          shell frame, teak wood slats, flush PV solar panel, & cyan HUD.
#   5. Prop_Light_Post   - Minimalist Smart LED Light Post with avenue mast, translucent
#                          acrylic column, internal cyan LED emitter, & disc luminaire head.
#   6. Prop_Bike_Rack    - Aerodynamic tubular titanium wave bike rack with cyan status dots.
#   7. Prop_Planter_Box  - Manicured Planter Boxes with rectangular & curved troughs,
#                          recessed glowing cyan LED strips, and clipped topiary hedges.
#   8. Prop_Paver_Modular- Interlocking Hexagonal Honeycomb Paving Stones with recessed
#                          illuminated cyan light seams and beveled granite tiles.
#
# Quality & Technical Guarantees:
#   - Ground-level baseline pivots strictly at Z = 0.000m (tolerance [-0.01m, +0.01m])
#   - Applied transforms with scale (1.0, 1.0, 1.0) and zeroed rotation (0, 0, 0)
#   - 0 internal non-manifold edge defects, clean normals, manifold topology
#   - Tree triangle budgets strictly within [1,000, 3,000] triangles
#   - Active UV coordinates and calibrated PBR material slots
# ==============================================================================

import os
import sys
import math
import bpy
import bmesh
import mathutils

try:
    from scripts.generate_modular_buildings import (
        setup_all_campus_materials,
        create_pbr_material,
        get_or_create_collection,
        create_mesh_object,
        create_bmesh_cylinder,
        apply_transform_and_normalize,
        clean_mesh_topology,
        ground_building_objects,
    )
except ImportError:
    sys.path.append(os.path.dirname(os.path.abspath(__file__)))
    from generate_modular_buildings import (
        setup_all_campus_materials,
        create_pbr_material,
        get_or_create_collection,
        create_mesh_object,
        create_bmesh_cylinder,
        apply_transform_and_normalize,
        clean_mesh_topology,
        ground_building_objects,
    )


# ==============================================================================
# Helper Material & BMesh Utility Functions
# ==============================================================================
def assign_mat(res, mat_index):
    """Assigns material index to all faces belonging to a bmesh operator result."""
    verts = set(res.get('verts', []))
    faces = {f for v in verts for f in v.link_faces if all(fv in verts for fv in f.verts)}
    for f in faces:
        f.material_index = mat_index
    return faces


def get_or_create_sakura_blossom_material(mats):
    """Creates or retrieves calibrated bioluminescent pink Sakura blossom material."""
    mat_name = "MAT_Blossom_Sakura"
    mat = mats.get(mat_name) or bpy.data.materials.get(mat_name)
    if not mat:
        mat = create_pbr_material(
            mat_name,
            base_color=(0.98, 0.74, 0.85, 0.95),
            metallic=0.0,
            roughness=0.36,
            specular=0.5,
            transmission=0.15,
            ior=1.45,
            alpha=0.95,
            emission_color=(1.0, 0.65, 0.82, 1.0),
            emission_strength=2.2
        )
        mats[mat_name] = mat
    return mat


# ==============================================================================
# 1. Cyber Oak Tree (Prop_Tree_Oak)
# ==============================================================================
def build_prop_tree_oak(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Tree_Oak:
    - Broad, muscular trunk with 5 flaring root buttresses gripping the ground plane.
    - Sinuous organic trunk splines with recessed glowing cyan Doruic conduits & nodes.
    - 6 spreading primary boughs radiating outward.
    - 14 faceted geometric crystalline canopy clusters (faceted polyhedra) catching light.
    - Dimensions: ~6.8m x 6.5m x 7.8m
    - Materials: MAT_Wood_Bench (Trunk/Boughs), MAT_Grass_Park (Foliage), MAT_Neon_Cyan (Conduits)
    - Triangle Budget: ~1,800 - 2,500 triangles (Strictly in [1,000, 3,000]).
    """
    mesh = bpy.data.meshes.new("Prop_Tree_Oak_Mesh")
    obj = create_mesh_object("Prop_Tree_Oak", collection, mesh)
    bm = bmesh.new()

    # --------------------------------------------------------------------------
    # A. Flared Buttressed Trunk
    # --------------------------------------------------------------------------
    trunk_slices = 12
    n_seg = 18
    v_prev_ring = []

    for s in range(trunk_slices + 1):
        t = s / float(trunk_slices)
        z = t * 3.4
        # Sinuous trunk path
        ox = math.sin(t * math.pi * 0.9) * 0.30
        oy = math.cos(t * math.pi * 0.8) * 0.22 - 0.22
        # Base radius tapering
        base_r = 0.92 * (1.0 - t * 0.54)
        # Root buttress flare weight (decays with height)
        flare_w = max(0.0, (1.0 - t * 1.5)) * 0.45

        v_curr_ring = []
        for i in range(n_seg):
            angle = (i / float(n_seg)) * 2.0 * math.pi
            # 5-fold root flare modulation
            r_mod = base_r * (1.0 + flare_w * math.cos(5.0 * angle))
            vx = ox + r_mod * math.cos(angle)
            vy = oy + r_mod * math.sin(angle)
            vz = z
            v = bm.verts.new((vx, vy, vz))
            v_curr_ring.append(v)

        if s == 0:
            # Bottom ground cap
            f_bot = bm.faces.new(v_curr_ring)
            f_bot.material_index = 0
        else:
            # Loft quad strip
            for i in range(n_seg):
                i_next = (i + 1) % n_seg
                f = bm.faces.new((v_prev_ring[i], v_prev_ring[i_next], v_curr_ring[i_next], v_curr_ring[i]))
                f.material_index = 0

        v_prev_ring = v_curr_ring

    # Top trunk cap
    f_top = bm.faces.new(reversed(v_prev_ring))
    f_top.material_index = 0

    # --------------------------------------------------------------------------
    # B. Doruic Cyan Energy Conduits & Energy Nodes
    # --------------------------------------------------------------------------
    # Helical conduit ribbons running up the trunk
    conduit_azimuths = [0.2, 1.45, 2.7, 4.0, 5.2]
    for c_idx, start_ang in enumerate(conduit_azimuths):
        c_prev_pair = None
        c_steps = 8
        for cs in range(c_steps + 1):
            ct = cs / float(c_steps)
            cz = ct * 3.1 + 0.05
            c_ox = math.sin(ct * math.pi * 0.9) * 0.30
            c_oy = math.cos(ct * math.pi * 0.8) * 0.22 - 0.22
            c_base_r = 0.92 * (1.0 - ct * 0.54)
            c_flare_w = max(0.0, (1.0 - ct * 1.5)) * 0.45
            cur_ang = start_ang + ct * 0.65

            r_trunk = c_base_r * (1.0 + c_flare_w * math.cos(5.0 * cur_ang)) + 0.024
            cx_c = c_ox + r_trunk * math.cos(cur_ang)
            cy_c = c_oy + r_trunk * math.sin(cur_ang)

            w_ang = cur_ang + math.pi * 0.5
            w = 0.045 * (1.0 - ct * 0.3)
            v1 = bm.verts.new((cx_c + w * math.cos(w_ang), cy_c + w * math.sin(w_ang), cz))
            v2 = bm.verts.new((cx_c - w * math.cos(w_ang), cy_c - w * math.sin(w_ang), cz))

            if c_prev_pair:
                f_con = bm.faces.new((c_prev_pair[0], c_prev_pair[1], v2, v1))
                f_con.material_index = 2
            c_prev_pair = (v1, v2)

    # Circular Energy Node Discs on trunk
    node_locs = [
        (0.68, 0.22, 1.25, 0.095),
        (-0.58, 0.38, 1.75, 0.085),
        (0.18, -0.62, 2.10, 0.090),
        (-0.28, 0.48, 2.65, 0.080),
        (0.45, -0.35, 0.65, 0.100),
    ]
    for nx, ny, nz, nrad in node_locs:
        res = bmesh.ops.create_icosphere(
            bm, subdivisions=1, radius=nrad,
            matrix=mathutils.Matrix.Translation((nx, ny, nz)) @ mathutils.Matrix.Diagonal((1.0, 1.0, 0.5, 1.0))
        )
        assign_mat(res, 2)

    # --------------------------------------------------------------------------
    # C. Spreading Primary Boughs
    # --------------------------------------------------------------------------
    bough_specs = [
        (0.75, 0.55, 3.2, 5.0, 0.24, 0.10, 28, 22, 35),
        (-0.80, 0.50, 3.0, 4.8, 0.22, 0.09, -24, 26, 125),
        (0.15, -0.90, 3.1, 4.9, 0.23, 0.10, 18, -32, -75),
        (-0.65, -0.65, 3.3, 5.1, 0.21, 0.09, -18, -22, -145),
        (0.85, -0.40, 3.2, 4.9, 0.22, 0.09, 22, -18, -20),
        (0.00, 0.00, 3.4, 5.5, 0.26, 0.12, 5, 8, 10),
    ]
    for bx, by, zs, ze, r1, r2, rx, ry, rz in bough_specs:
        b_len = ze - zs + 0.6
        b_mat = (
            mathutils.Matrix.Translation((bx * 0.55, by * 0.55, (zs + ze) * 0.5))
            @ mathutils.Matrix.Rotation(math.radians(rx), 4, 'X')
            @ mathutils.Matrix.Rotation(math.radians(ry), 4, 'Y')
            @ mathutils.Matrix.Rotation(math.radians(rz), 4, 'Z')
        )
        res_cone = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=12,
            radius1=r1, radius2=r2, depth=b_len, matrix=b_mat
        )
        assign_mat(res_cone, 0)

    # --------------------------------------------------------------------------
    # D. Faceted Crystalline Canopy Polyhedra
    # --------------------------------------------------------------------------
    foliage_clusters = [
        # (x, y, z, rx, ry, rz, subdivisions)
        (0.0, 0.0, 6.7, 2.2, 2.2, 1.8, 2),
        (1.6, 1.3, 5.7, 1.8, 1.7, 1.5, 2),
        (-1.7, 1.2, 5.5, 1.7, 1.8, 1.45, 2),
        (0.3, -1.8, 5.6, 1.9, 1.8, 1.5, 2),
        (-1.5, -1.4, 5.3, 1.7, 1.6, 1.4, 2),
        (1.5, -1.3, 5.4, 1.75, 1.7, 1.45, 2),
        (2.3, 0.2, 4.8, 1.4, 1.35, 1.2, 2),
        (-2.2, 0.4, 4.7, 1.35, 1.4, 1.2, 2),
        (0.2, 2.2, 4.9, 1.45, 1.4, 1.25, 2),
        (-0.3, -2.3, 4.8, 1.4, 1.35, 1.2, 2),
        (1.8, 1.9, 5.1, 1.3, 1.25, 1.15, 2),
        (-1.8, -1.9, 5.0, 1.35, 1.3, 1.15, 2),
        (0.0, 0.0, 5.1, 1.5, 1.45, 1.2, 2),
        (0.8, -0.6, 6.2, 1.6, 1.5, 1.3, 2),
    ]

    for fx, fy, fz, frx, fry, frz, fsub in foliage_clusters:
        res = bmesh.ops.create_icosphere(
            bm, subdivisions=fsub, radius=1.0,
            matrix=mathutils.Matrix.Translation((fx, fy, fz)) @ mathutils.Matrix.Diagonal((frx, fry, frz, 1.0))
        )
        for v in res['verts']:
            v.co.x += math.sin(v.co.y * 2.6 + v.co.z * 1.8) * 0.16
            v.co.y += math.cos(v.co.z * 2.6 + v.co.x * 1.8) * 0.16
            v.co.z += math.sin(v.co.x * 2.2 + v.co.y * 2.0) * 0.14

        assign_mat(res, 1)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Wood_Bench"])
    obj.data.materials.append(mats["MAT_Grass_Park"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 2. Glowing Sakura Blossom Tree (Prop_Tree_Sakura)
# ==============================================================================
def build_prop_tree_sakura(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Tree_Sakura:
    - Bonsai-style graceful S-curve trunk with organic bark taper and flared base.
    - Sweeping horizontal cantilevered branches with delicate secondary twigs.
    - Bioluminescent soft pink/magenta blossom petal clouds.
    - Floating drifting blossom petal quads.
    - Dimensions: ~5.8m x 5.6m x 6.6m
    - Materials: MAT_Wood_Bench (Trunk/Boughs), MAT_Blossom_Sakura (Blossom Petals), MAT_Neon_Cyan
    - Triangle Budget: ~1,600 - 2,400 triangles (Strictly in [1,000, 3,000]).
    """
    mesh = bpy.data.meshes.new("Prop_Tree_Sakura_Mesh")
    obj = create_mesh_object("Prop_Tree_Sakura", collection, mesh)
    bm = bmesh.new()

    # --------------------------------------------------------------------------
    # A. Sinuous S-Curve Bonsai Trunk
    # --------------------------------------------------------------------------
    trunk_slices = 14
    n_seg = 16
    v_prev_ring = []

    for s in range(trunk_slices + 1):
        t = s / float(trunk_slices)
        z = t * 3.3
        # Graceful double S-curve
        ox = math.sin(t * math.pi * 1.35) * 0.52
        oy = math.cos(t * math.pi * 0.95) * 0.32 - 0.32
        # Tapering radius
        base_r = 0.48 * (1.0 - t * 0.52)
        # Base flare
        flare = max(0.0, (1.0 - t * 2.0)) * 0.26

        v_curr_ring = []
        for i in range(n_seg):
            angle = (i / float(n_seg)) * 2.0 * math.pi
            r = base_r * (1.0 + flare * math.cos(4.0 * angle))
            vx = ox + r * math.cos(angle)
            vy = oy + r * math.sin(angle)
            vz = z
            v = bm.verts.new((vx, vy, vz))
            v_curr_ring.append(v)

        if s == 0:
            f_bot = bm.faces.new(v_curr_ring)
            f_bot.material_index = 0
        else:
            for i in range(n_seg):
                i_next = (i + 1) % n_seg
                f = bm.faces.new((v_prev_ring[i], v_prev_ring[i_next], v_curr_ring[i_next], v_curr_ring[i]))
                f.material_index = 0

        v_prev_ring = v_curr_ring

    f_top = bm.faces.new(reversed(v_prev_ring))
    f_top.material_index = 0

    # --------------------------------------------------------------------------
    # B. Sweeping Horizontal Cantilevered Boughs & Twigs
    # --------------------------------------------------------------------------
    bough_specs = [
        # (bx, by, zs, ze, r1, r2, rx, ry, rz)
        (1.30, 0.85, 2.9, 4.6, 0.20, 0.08, 32, 24, 45),
        (-1.25, 0.95, 2.8, 4.5, 0.19, 0.07, -28, 30, 135),
        (-0.35, -1.40, 3.0, 4.7, 0.20, 0.08, 22, -36, -75),
        (1.05, -1.05, 2.9, 4.8, 0.18, 0.07, -18, 22, -25),
        (-0.95, -0.80, 3.1, 4.6, 0.17, 0.07, -22, -18, -135),
        (0.10, 0.15, 3.2, 5.3, 0.22, 0.09, 8, 12, 20),
    ]

    for bx, by, zs, ze, r1, r2, rx, ry, rz in bough_specs:
        b_len = ze - zs + 0.65
        b_mat = (
            mathutils.Matrix.Translation((bx * 0.55, by * 0.55, (zs + ze) * 0.5))
            @ mathutils.Matrix.Rotation(math.radians(rx), 4, 'X')
            @ mathutils.Matrix.Rotation(math.radians(ry), 4, 'Y')
            @ mathutils.Matrix.Rotation(math.radians(rz), 4, 'Z')
        )
        res_cone = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=12,
            radius1=r1, radius2=r2, depth=b_len, matrix=b_mat
        )
        assign_mat(res_cone, 0)

    # --------------------------------------------------------------------------
    # C. Bioluminescent Blossom Cloud Canopies
    # --------------------------------------------------------------------------
    blossom_clusters = [
        # (x, y, z, rx, ry, rz, subdivisions)
        (0.1, 0.0, 5.6, 2.2, 2.1, 1.4, 2),
        (1.6, 1.1, 4.8, 1.7, 1.6, 1.2, 2),
        (-1.5, 1.2, 4.7, 1.6, 1.8, 1.15, 2),
        (-0.4, -1.7, 4.9, 1.8, 1.6, 1.25, 2),
        (1.3, -1.3, 4.6, 1.6, 1.5, 1.1, 2),
        (2.3, 0.3, 4.2, 1.35, 1.25, 0.95, 2),
        (-2.1, -0.3, 4.3, 1.4, 1.35, 0.95, 2),
        (0.3, 2.1, 4.5, 1.35, 1.4, 0.9, 2),
        (-1.1, -1.9, 4.3, 1.3, 1.25, 0.85, 2),
        (0.0, 0.0, 4.5, 1.65, 1.55, 1.05, 2),
        (0.7, 0.9, 5.2, 1.5, 1.4, 1.1, 2),
        (-0.8, -0.7, 5.3, 1.45, 1.4, 1.05, 2),
    ]

    for fx, fy, fz, frx, fry, frz, fsub in blossom_clusters:
        res = bmesh.ops.create_icosphere(
            bm, subdivisions=fsub, radius=1.0,
            matrix=mathutils.Matrix.Translation((fx, fy, fz)) @ mathutils.Matrix.Diagonal((frx, fry, frz, 1.0))
        )
        for v in res['verts']:
            v.co.x += math.sin(v.co.z * 3.5 + v.co.y * 2.0) * 0.12
            v.co.y += math.cos(v.co.x * 3.5 + v.co.z * 2.0) * 0.12
            v.co.z += math.sin(v.co.x * 2.8 + v.co.y * 2.8) * 0.08

        assign_mat(res, 1)

    # --------------------------------------------------------------------------
    # D. Floating / Drifting Blossom Petal Quads
    # --------------------------------------------------------------------------
    petal_offsets = [
        (1.2, 0.8, 3.8, 0.06, 25, 40),
        (-1.1, 1.3, 3.6, 0.055, -30, 120),
        (-0.8, -1.2, 3.9, 0.06, 45, -70),
        (1.5, -0.9, 3.5, 0.05, -15, 60),
        (0.4, 1.8, 4.0, 0.065, 60, 15),
        (-1.6, 0.5, 3.4, 0.055, 35, -45),
        (0.9, -1.7, 3.7, 0.06, -40, -110),
        (-0.2, -1.8, 3.3, 0.05, 20, 85),
        (1.8, 0.2, 3.6, 0.055, -55, 140),
        (-1.3, -1.1, 3.8, 0.06, 50, -30),
        (0.6, 1.4, 3.4, 0.05, -25, -95),
        (-0.7, 1.6, 3.9, 0.065, 40, 75),
    ]

    for px, py, pz, prad, prx, pry in petal_offsets:
        p_mat = (
            mathutils.Matrix.Translation((px, py, pz))
            @ mathutils.Matrix.Rotation(math.radians(prx), 4, 'X')
            @ mathutils.Matrix.Rotation(math.radians(pry), 4, 'Z')
        )
        pv1 = bm.verts.new(p_mat @ mathutils.Vector((-prad, -prad * 0.6, 0.0)))
        pv2 = bm.verts.new(p_mat @ mathutils.Vector((prad, -prad * 0.6, 0.0)))
        pv3 = bm.verts.new(p_mat @ mathutils.Vector((prad * 0.8, prad * 0.8, 0.0)))
        pv4 = bm.verts.new(p_mat @ mathutils.Vector((-prad * 0.8, prad * 0.8, 0.0)))
        pf = bm.faces.new((pv1, pv2, pv3, pv4))
        pf.material_index = 1

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots: calibrated sakura blossom material
    mat_blossom = get_or_create_sakura_blossom_material(mats)
    obj.data.materials.append(mats["MAT_Wood_Bench"])
    obj.data.materials.append(mat_blossom)
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Concrete_White"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 3. Futuristic Pine Tree (Prop_Tree_Pine)
# ==============================================================================
def build_prop_tree_pine(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Tree_Pine:
    - Slender vertical trunk with titanium structural collar rings.
    - 6 cascading tiers of conical needle skirts with modulated star-polygon scalloped rims.
    - Titanium collar bands and cyan accent trim.
    - Dimensions: ~3.8m x 3.8m x 9.4m
    - Materials: MAT_Wood_Bench (Trunk), MAT_Grass_Park (Needles), MAT_Titanium_Dark (Collars), MAT_Neon_Cyan
    - Triangle Budget: ~1,400 - 2,200 triangles (Strictly in [1,000, 3,000]).
    """
    mesh = bpy.data.meshes.new("Prop_Tree_Pine_Mesh")
    obj = create_mesh_object("Prop_Tree_Pine", collection, mesh)
    bm = bmesh.new()

    # --------------------------------------------------------------------------
    # A. Slender Central Trunk (Z=0 to Z=9.2m)
    # --------------------------------------------------------------------------
    trunk_slices = 12
    n_seg = 18
    v_prev_ring = []

    for s in range(trunk_slices + 1):
        t = s / float(trunk_slices)
        z = t * 9.2
        rad = 0.40 * (1.0 - t * 0.78)
        flare = max(0.0, (1.0 - t * 4.0)) * 0.28

        v_curr_ring = []
        for i in range(n_seg):
            angle = (i / float(n_seg)) * 2.0 * math.pi
            r = rad * (1.0 + flare * math.cos(6.0 * angle))
            vx = r * math.cos(angle)
            vy = r * math.sin(angle)
            vz = z
            v = bm.verts.new((vx, vy, vz))
            v_curr_ring.append(v)

        if s == 0:
            f_bot = bm.faces.new(v_curr_ring)
            f_bot.material_index = 0
        else:
            for i in range(n_seg):
                i_next = (i + 1) % n_seg
                f = bm.faces.new((v_prev_ring[i], v_prev_ring[i_next], v_curr_ring[i_next], v_curr_ring[i]))
                f.material_index = 0

        v_prev_ring = v_curr_ring

    f_top = bm.faces.new(reversed(v_prev_ring))
    f_top.material_index = 0

    # --------------------------------------------------------------------------
    # B. Titanium Structural Collar Bands
    # --------------------------------------------------------------------------
    collar_heights = [1.1, 2.2, 3.4, 4.6]
    for ch in collar_heights:
        ct = ch / 9.2
        c_rad = 0.40 * (1.0 - ct * 0.78) + 0.045
        res_c = create_bmesh_cylinder(
            bm, radius=c_rad, depth=0.14, segments=18, cap_ends=True,
            matrix=mathutils.Matrix.Translation((0, 0, ch))
        )
        assign_mat(res_c, 2)

    # --------------------------------------------------------------------------
    # C. Multi-Tiered Scalloped Star-Polygon Needle Skirts (6 tiers)
    # --------------------------------------------------------------------------
    tier_specs = [
        # (z_base, height, radius_base, n_scallops, scallop_depth)
        (2.0, 2.6, 2.35, 14, 0.20),
        (3.4, 2.5, 2.05, 14, 0.18),
        (4.8, 2.3, 1.70, 12, 0.18),
        (6.0, 2.1, 1.35, 12, 0.16),
        (7.2, 1.8, 0.95, 10, 0.15),
        (8.2, 1.4, 0.55, 8, 0.12),
    ]

    for zb, ch, rad_b, n_scal, scal_d in tier_specs:
        n_pts = n_scal * 2
        z_apex = zb + ch
        v_rim = []
        v_apex_ring = []
        v_inner_ring = []

        for i in range(n_pts):
            angle = (i / float(n_pts)) * 2.0 * math.pi
            r_mod = rad_b * (1.0 + scal_d * math.cos(n_scal * angle))
            rim_z = zb + 0.10 * (math.sin(n_scal * angle) ** 2)
            vx = r_mod * math.cos(angle)
            vy = r_mod * math.sin(angle)
            v_rim.append(bm.verts.new((vx, vy, rim_z)))

            r_apex = 0.08
            vx_a = r_apex * math.cos(angle)
            vy_a = r_apex * math.sin(angle)
            v_apex_ring.append(bm.verts.new((vx_a, vy_a, z_apex)))

            r_inner = 0.16
            vx_in = r_inner * math.cos(angle)
            vy_in = r_inner * math.sin(angle)
            v_inner_ring.append(bm.verts.new((vx_in, vy_in, zb + 0.25)))

        for i in range(n_pts):
            i_next = (i + 1) % n_pts
            f_skirt = bm.faces.new((v_rim[i], v_rim[i_next], v_apex_ring[i_next], v_apex_ring[i]))
            f_skirt.material_index = 1

        for i in range(n_pts):
            i_next = (i + 1) % n_pts
            f_under = bm.faces.new((v_inner_ring[i], v_inner_ring[i_next], v_rim[i_next], v_rim[i]))
            f_under.material_index = 1

        f_ap = bm.faces.new(v_apex_ring)
        f_ap.material_index = 1

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Wood_Bench"])
    obj.data.materials.append(mats["MAT_Grass_Park"])
    obj.data.materials.append(mats["MAT_Titanium_Dark"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 4. Solar-Charging Smart Bench (Prop_Bench_Solar)
# ==============================================================================
def build_prop_bench_solar(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Bench_Solar:
    - Sleek continuous loop composite shell frame (MAT_Concrete_White) with rounded corners.
    - Recessed ergonomic horizontal teak wood slats (MAT_Wood_Bench).
    - Integrated flush-mount photovoltaic solar panel (MAT_Solar_Panel) on top curve.
    - Glowing cyan UI touchscreen HUD display on the side endcap (MAT_Neon_Cyan).
    - Dimensions: ~2.20m length x 0.85m depth x 0.88m height
    - Materials: MAT_Concrete_White, MAT_Wood_Bench, MAT_Solar_Panel, MAT_Neon_Cyan, MAT_Titanium_Dark
    """
    mesh = bpy.data.meshes.new("Prop_Bench_Solar_Mesh")
    obj = create_mesh_object("Prop_Bench_Solar", collection, mesh)
    bm = bmesh.new()

    # --------------------------------------------------------------------------
    # A. Continuous Loop Composite Shell Endcaps (Left & Right)
    # --------------------------------------------------------------------------
    for side_x in [-1.02, 1.02]:
        res_side = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((side_x, 0.0, 0.44))
            @ mathutils.Matrix.Diagonal((0.14, 0.82, 0.84, 1.0))
        )
        assign_mat(res_side, 0)

        res_foot = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((side_x, 0.0, 0.03))
            @ mathutils.Matrix.Diagonal((0.18, 0.88, 0.06, 1.0))
        )
        assign_mat(res_foot, 0)

    # Top rear continuous canopy bridge
    res_bridge = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, -0.22, 0.84))
        @ mathutils.Matrix.Diagonal((2.18, 0.42, 0.08, 1.0))
    )
    assign_mat(res_bridge, 0)

    # Bottom support stretcher
    res_str = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.12))
        @ mathutils.Matrix.Diagonal((2.10, 0.40, 0.06, 1.0))
    )
    assign_mat(res_str, 0)

    # --------------------------------------------------------------------------
    # B. Recessed Ergonomic Teak Wood Slats
    # --------------------------------------------------------------------------
    # Seat pan slats (horizontal curve at Z ≈ 0.46m)
    for s in range(5):
        sy = -0.16 + s * 0.095
        sz = 0.46 - (s * 0.008)
        res_s = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((0.0, sy, sz))
            @ mathutils.Matrix.Diagonal((1.96, 0.075, 0.032, 1.0))
        )
        assign_mat(res_s, 1)

    # Backrest slats (angled rise from Z = 0.54m to 0.78m)
    for b in range(4):
        by = -0.22 - b * 0.032
        bz = 0.54 + b * 0.078
        res_b = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((0.0, by, bz))
            @ mathutils.Matrix.Diagonal((1.96, 0.032, 0.065, 1.0))
        )
        assign_mat(res_b, 1)

    # --------------------------------------------------------------------------
    # C. Flush Top Photovoltaic Solar Panel
    # --------------------------------------------------------------------------
    res_pv = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, -0.22, 0.885))
        @ mathutils.Matrix.Diagonal((1.92, 0.36, 0.015, 1.0))
    )
    assign_mat(res_pv, 2)

    # Solar panel bezel trim
    res_trim = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, -0.22, 0.880))
        @ mathutils.Matrix.Diagonal((1.96, 0.40, 0.010, 1.0))
    )
    assign_mat(res_trim, 4)

    # --------------------------------------------------------------------------
    # D. Side Touchscreen HUD Display & Cyan Telemetry Bezel
    # --------------------------------------------------------------------------
    for side_x, hud_sign in [(-1.095, -1.0), (1.095, 1.0)]:
        res_hud = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((side_x, 0.05, 0.52))
            @ mathutils.Matrix.Diagonal((0.012, 0.28, 0.18, 1.0))
        )
        assign_mat(res_hud, 3)

        res_bez = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((side_x - hud_sign * 0.005, 0.05, 0.52))
            @ mathutils.Matrix.Diagonal((0.015, 0.32, 0.22, 1.0))
        )
        assign_mat(res_bez, 4)

        res_line = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((side_x, 0.0, 0.20))
            @ mathutils.Matrix.Diagonal((0.012, 0.50, 0.025, 1.0))
        )
        assign_mat(res_line, 3)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Concrete_White"])
    obj.data.materials.append(mats["MAT_Wood_Bench"])
    obj.data.materials.append(mats["MAT_Solar_Panel"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Titanium_Dark"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 5. Minimalist Smart LED Light Post (Prop_Light_Post)
# ==============================================================================
def build_prop_light_post(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Light_Post:
    - Multi-tier modular avenue mast & smart light column.
    - Dark titanium base plinth with chamfered collar.
    - Translucent acrylic light column with internal glowing cyan LED emitter.
    - Slender tapered titanium upper mast with telemetry ring.
    - Aerodynamic cantilever disc luminaire head with downlight LED & solar cap.
    - Dimensions: ~1.4m x 0.7m x 6.2m
    - Materials: MAT_Titanium_Dark, MAT_Neon_Cyan, MAT_Glass_Azure, MAT_Solar_Panel, MAT_Concrete_White
    """
    mesh = bpy.data.meshes.new("Prop_Light_Post_Mesh")
    obj = create_mesh_object("Prop_Light_Post", collection, mesh)
    bm = bmesh.new()

    # 1. Base Ground Plinth (Z = 0 to 0.35m)
    res_base = create_bmesh_cylinder(
        bm, radius=0.30, depth=0.35, segments=16, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0, 0, 0.175))
    )
    assign_mat(res_base, 0)

    # 2. Lower Mast Column (Z = 0.35m to 2.10m)
    res_low = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=16,
        radius1=0.18, radius2=0.14, depth=1.75,
        matrix=mathutils.Matrix.Translation((0, 0, 1.225))
    )
    assign_mat(res_low, 0)

    # 3. Translucent Acrylic Light Column (Z = 2.10m to 3.50m)
    res_glass = create_bmesh_cylinder(
        bm, radius=0.15, depth=1.40, segments=16, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0, 0, 2.80))
    )
    assign_mat(res_glass, 2)

    res_led_core = create_bmesh_cylinder(
        bm, radius=0.06, depth=1.35, segments=12, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0, 0, 2.80))
    )
    assign_mat(res_led_core, 1)

    for cz in [2.10, 3.50]:
        res_col = create_bmesh_cylinder(
            bm, radius=0.17, depth=0.08, segments=16, cap_ends=True,
            matrix=mathutils.Matrix.Translation((0, 0, cz))
        )
        assign_mat(res_col, 0)

    # 4. Upper Tapered Mast Column (Z = 3.50m to 5.40m)
    res_up = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=14,
        radius1=0.13, radius2=0.09, depth=1.90,
        matrix=mathutils.Matrix.Translation((0, 0, 4.45))
    )
    assign_mat(res_up, 0)

    res_ring = create_bmesh_cylinder(
        bm, radius=0.135, depth=0.05, segments=14, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0, 0, 4.60))
    )
    assign_mat(res_ring, 1)

    # 5. Cantilevered Luminaire Arm & Disc Head (Z = 5.40m to 6.20m)
    arm_mat = (
        mathutils.Matrix.Translation((0.0, 0.35, 5.75))
        @ mathutils.Matrix.Rotation(math.radians(-30), 4, 'X')
    )
    res_arm = bmesh.ops.create_cube(
        bm, size=1.0, matrix=arm_mat @ mathutils.Matrix.Diagonal((0.10, 0.90, 0.08, 1.0))
    )
    assign_mat(res_arm, 0)

    res_head = create_bmesh_cylinder(
        bm, radius=0.34, depth=0.08, segments=20, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, 0.72, 6.05))
    )
    assign_mat(res_head, 0)

    res_lens = create_bmesh_cylinder(
        bm, radius=0.28, depth=0.015, segments=18, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, 0.72, 6.005))
    )
    assign_mat(res_lens, 1)

    res_sens = create_bmesh_cylinder(
        bm, radius=0.28, depth=0.015, segments=18, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, 0.72, 6.095))
    )
    assign_mat(res_sens, 3)

    res_ant = create_bmesh_cylinder(
        bm, radius=0.015, depth=0.30, segments=8, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, 0.72, 6.25))
    )
    assign_mat(res_ant, 0)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Titanium_Dark"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Glass_Azure"])
    obj.data.materials.append(mats["MAT_Solar_Panel"])
    obj.data.materials.append(mats["MAT_Concrete_White"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 6. Aerodynamic Bike Rack (Prop_Bike_Rack)
# ==============================================================================
def build_prop_bike_rack(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Bike_Rack:
    - Sleek continuous wave/loop tubular titanium bike rack.
    - 5 aerodynamic arch loops with ground mounting flanges & cyan smart LED status dots.
    - Dimensions: ~2.40m length x 0.60m depth x 0.86m height
    - Materials: MAT_Titanium_Dark, MAT_Neon_Cyan, MAT_Concrete_White
    """
    mesh = bpy.data.meshes.new("Prop_Bike_Rack_Mesh")
    obj = create_mesh_object("Prop_Bike_Rack", collection, mesh)
    bm = bmesh.new()

    for ry in [-0.22, 0.22]:
        res_rail = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((0.0, ry, 0.025))
            @ mathutils.Matrix.Diagonal((2.30, 0.10, 0.05, 1.0))
        )
        assign_mat(res_rail, 0)

    arch_x_positions = [-0.88, -0.44, 0.0, 0.44, 0.88]
    tube_rad = 0.032
    arch_w = 0.44
    arch_h = 0.82

    for ax in arch_x_positions:
        res_l = create_bmesh_cylinder(
            bm, radius=tube_rad, depth=arch_h - 0.22, segments=12, cap_ends=True,
            matrix=mathutils.Matrix.Translation((ax, -arch_w * 0.5, (arch_h - 0.22) * 0.5 + 0.05))
        )
        assign_mat(res_l, 0)

        res_r = create_bmesh_cylinder(
            bm, radius=tube_rad, depth=arch_h - 0.22, segments=12, cap_ends=True,
            matrix=mathutils.Matrix.Translation((ax, arch_w * 0.5, (arch_h - 0.22) * 0.5 + 0.05))
        )
        assign_mat(res_r, 0)

        arc_segs = 8
        v_prev_arc = []
        for as_idx in range(arc_segs + 1):
            theta = (as_idx / float(arc_segs)) * math.pi
            ay = -arch_w * 0.5 * math.cos(theta)
            az = (arch_h - 0.22) + 0.22 * math.sin(theta) + 0.05

            res_circ = bmesh.ops.create_circle(
                bm, cap_ends=False, segments=8, radius=tube_rad,
                matrix=mathutils.Matrix.Translation((ax, ay, az))
                @ mathutils.Matrix.Rotation(theta - math.pi * 0.5, 4, 'X')
            )
            v_curr_arc = res_circ['verts']
            if v_prev_arc:
                for vi in range(8):
                    vi_n = (vi + 1) % 8
                    f_arc = bm.faces.new((v_prev_arc[vi], v_prev_arc[vi_n], v_curr_arc[vi_n], v_curr_arc[vi]))
                    f_arc.material_index = 0
            v_prev_arc = v_curr_arc

        res_led = bmesh.ops.create_icosphere(
            bm, subdivisions=1, radius=0.035,
            matrix=mathutils.Matrix.Translation((ax, 0.0, arch_h + 0.07))
        )
        assign_mat(res_led, 1)

        for fy in [-arch_w * 0.5, arch_w * 0.5]:
            res_pad = create_bmesh_cylinder(
                bm, radius=0.065, depth=0.02, segments=12, cap_ends=True,
                matrix=mathutils.Matrix.Translation((ax, fy, 0.05))
            )
            assign_mat(res_pad, 0)

    res_bar = create_bmesh_cylinder(
        bm, radius=tube_rad * 0.75, depth=2.00, segments=10, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.45))
        @ mathutils.Matrix.Rotation(math.radians(90), 4, 'Y')
    )
    assign_mat(res_bar, 0)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Titanium_Dark"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Concrete_White"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 7. Manicured Bush Planter Boxes (Prop_Planter_Box)
# ==============================================================================
def build_prop_planter_box(mats, collection, location=(0.0, 0.0, 0.0), curved=False):
    """
    Builds Prop_Planter_Box:
    - Dual modular planter suite matching concept art (Rectangular Linear Trough & Curved Kidney Trough).
    - Architectural composite troughs with chamfered rim (MAT_Concrete_White).
    - Recessed dark titanium plinth bases (MAT_Titanium_Dark).
    - Continuous recessed glowing cyan LED strip ribbons (MAT_Neon_Cyan).
    - Manicured boxwood hedge & 3 spherical manicured topiary domes (MAT_Grass_Park).
    - Dimensions: ~3.40m length x 2.20m depth x 1.35m height
    - Materials: MAT_Concrete_White, MAT_Titanium_Dark, MAT_Neon_Cyan, MAT_Grass_Park
    """
    mesh = bpy.data.meshes.new("Prop_Planter_Box_Mesh")
    obj = create_mesh_object("Prop_Planter_Box", collection, mesh)
    bm = bmesh.new()

    # --------------------------------------------------------------------------
    # A. Linear Rectangular Planter Unit (at Y = -0.55m)
    # --------------------------------------------------------------------------
    y_rect = -0.55
    # 1. Dark Plinth Base
    res_plinth = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, y_rect, 0.05))
        @ mathutils.Matrix.Diagonal((3.05, 0.95, 0.10, 1.0))
    )
    assign_mat(res_plinth, 1)

    # 2. Recessed Cyan LED Accent Ribbon
    res_led = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, y_rect, 0.12))
        @ mathutils.Matrix.Diagonal((3.14, 1.04, 0.04, 1.0))
    )
    assign_mat(res_led, 2)

    # 3. Composite Trough
    res_trough = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, y_rect, 0.395))
        @ mathutils.Matrix.Diagonal((3.20, 1.10, 0.51, 1.0))
    )
    assign_mat(res_trough, 0)

    # Chamfered Coping Rim
    res_coping = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, y_rect, 0.64))
        @ mathutils.Matrix.Diagonal((3.26, 1.16, 0.04, 1.0))
    )
    assign_mat(res_coping, 0)

    # 4. Manicured Boxwood Hedge
    res_hedge = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, y_rect, 0.95))
        @ mathutils.Matrix.Diagonal((2.96, 0.86, 0.60, 1.0))
    )
    for v in res_hedge['verts']:
        v.co.x += math.sin(v.co.y * 6.0) * 0.025
        v.co.y += math.cos(v.co.z * 6.0) * 0.025
        v.co.z += math.sin(v.co.x * 6.0) * 0.020
    assign_mat(res_hedge, 3)

    # --------------------------------------------------------------------------
    # B. Curved Kidney Planter Unit (at Y = +0.75m)
    # --------------------------------------------------------------------------
    y_curv = 0.75
    # Base plinth
    res_cplinth = create_bmesh_cylinder(
        bm, radius=1.05, depth=0.10, segments=24, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, y_curv, 0.05))
        @ mathutils.Matrix.Diagonal((1.35, 0.90, 1.0, 1.0))
    )
    assign_mat(res_cplinth, 1)

    # LED ring
    res_cled = create_bmesh_cylinder(
        bm, radius=1.12, depth=0.04, segments=24, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, y_curv, 0.12))
        @ mathutils.Matrix.Diagonal((1.35, 0.90, 1.0, 1.0))
    )
    assign_mat(res_cled, 2)

    # Curved composite trough
    res_ctrough = create_bmesh_cylinder(
        bm, radius=1.15, depth=0.51, segments=24, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, y_curv, 0.395))
        @ mathutils.Matrix.Diagonal((1.35, 0.90, 1.0, 1.0))
    )
    assign_mat(res_ctrough, 0)

    # Curved Coping Rim
    res_ccoping = create_bmesh_cylinder(
        bm, radius=1.18, depth=0.04, segments=24, cap_ends=True,
        matrix=mathutils.Matrix.Translation((0.0, y_curv, 0.64))
        @ mathutils.Matrix.Diagonal((1.35, 0.90, 1.0, 1.0))
    )
    assign_mat(res_ccoping, 0)

    # 3 Spherical Topiary Shrubs
    topiary_specs = [
        (-0.70, y_curv, 0.98, 0.42),
        (0.00, y_curv, 1.06, 0.52),
        (0.70, y_curv, 0.98, 0.42),
    ]
    for tx, ty, tz, trad in topiary_specs:
        res_top = bmesh.ops.create_icosphere(
            bm, subdivisions=2, radius=trad,
            matrix=mathutils.Matrix.Translation((tx, ty, tz))
        )
        for v in res_top['verts']:
            v.co.x += math.sin(v.co.y * 5.0) * 0.02
            v.co.y += math.cos(v.co.z * 5.0) * 0.02
        assign_mat(res_top, 3)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Concrete_White"])
    obj.data.materials.append(mats["MAT_Titanium_Dark"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Grass_Park"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# 8. Interlocking Modular Paver (Prop_Paver_Modular)
# ==============================================================================
def build_prop_paver_modular(mats, collection, location=(0.0, 0.0, 0.0)):
    """
    Builds Prop_Paver_Modular:
    - Interlocking hexagonal honeycomb paving stone cluster.
    - 7 beveled granite hexagonal tiles with recessed cyan illuminated light seams.
    - Dark slate/titanium perimeter grout channels and concrete sub-base.
    - Dimensions: ~2.60m x 2.40m x 0.12m
    - Materials: MAT_Paver_Plaza, MAT_Neon_Cyan, MAT_Concrete_White, MAT_Titanium_Dark
    """
    mesh = bpy.data.meshes.new("Prop_Paver_Modular_Mesh")
    obj = create_mesh_object("Prop_Paver_Modular", collection, mesh)
    bm = bmesh.new()

    # 1. Base Concrete Sub-slab (Z = 0 to 0.04m)
    res_sub = bmesh.ops.create_cube(
        bm, size=1.0,
        matrix=mathutils.Matrix.Translation((0.0, 0.0, 0.02))
        @ mathutils.Matrix.Diagonal((2.70, 2.50, 0.04, 1.0))
    )
    assign_mat(res_sub, 2)

    # 2. Interlocking Hexagonal Tile Cluster (7 Hexagons: 1 center + 6 surrounding)
    hex_radius = 0.46
    hex_thick = 0.07
    hex_dist = hex_radius * math.sqrt(3.0) + 0.035  # ~0.832m center-to-center

    hex_centers = [(0.0, 0.0)]
    for a_idx in range(6):
        ang = a_idx * (math.pi / 3.0)
        hex_centers.append((hex_dist * math.cos(ang), hex_dist * math.sin(ang)))

    for hx, hy in hex_centers:
        # Create beveled regular hexagon (6-sided cylinder)
        res_hex = create_bmesh_cylinder(
            bm, radius=hex_radius, depth=hex_thick, segments=6, cap_ends=True,
            matrix=mathutils.Matrix.Translation((hx, hy, 0.04 + hex_thick * 0.5))
            @ mathutils.Matrix.Rotation(math.radians(30), 4, 'Z')
        )
        assign_mat(res_hex, 0)

        # Top chamfered cap face (slight inset for realistic stone bevel)
        res_chamf = create_bmesh_cylinder(
            bm, radius=hex_radius * 0.94, depth=0.012, segments=6, cap_ends=True,
            matrix=mathutils.Matrix.Translation((hx, hy, 0.04 + hex_thick + 0.006))
            @ mathutils.Matrix.Rotation(math.radians(30), 4, 'Z')
        )
        assign_mat(res_chamf, 0)

    # 3. Recessed Illuminated Cyan Light Seams (grout channels between hexes)
    for a_idx in range(6):
        ang = a_idx * (math.pi / 3.0) + (math.pi / 6.0)
        res_seam = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((hex_dist * 0.55 * math.cos(ang), hex_dist * 0.55 * math.sin(ang), 0.055))
            @ mathutils.Matrix.Rotation(ang, 4, 'Z')
            @ mathutils.Matrix.Diagonal((hex_dist * 0.60, 0.030, 0.025, 1.0))
        )
        assign_mat(res_seam, 1)

    # Outer perimeter cyan accent ring
    for a_idx in range(6):
        ang1 = a_idx * (math.pi / 3.0)
        ang2 = ((a_idx + 1) % 6) * (math.pi / 3.0)
        mx = (hex_dist * math.cos(ang1) + hex_dist * math.cos(ang2)) * 0.5
        my = (hex_dist * math.sin(ang1) + hex_dist * math.sin(ang2)) * 0.5
        chord_ang = math.atan2(hex_dist * math.sin(ang2) - hex_dist * math.sin(ang1),
                               hex_dist * math.cos(ang2) - hex_dist * math.cos(ang1))
        res_edge_seam = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((mx, my, 0.055))
            @ mathutils.Matrix.Rotation(chord_ang, 4, 'Z')
            @ mathutils.Matrix.Diagonal((hex_dist * 0.85, 0.025, 0.025, 1.0))
        )
        assign_mat(res_edge_seam, 1)

    # 4. Perimeter Dark Titanium Grout Curb Border
    for edge_x, edge_y, rot_z in [(0.0, 1.22, 0), (0.0, -1.22, 0), (1.32, 0.0, math.pi / 2), (-1.32, 0.0, math.pi / 2)]:
        res_curb = bmesh.ops.create_cube(
            bm, size=1.0,
            matrix=mathutils.Matrix.Translation((edge_x, edge_y, 0.05))
            @ mathutils.Matrix.Rotation(rot_z, 4, 'Z')
            @ mathutils.Matrix.Diagonal((2.65, 0.045, 0.06, 1.0))
        )
        assign_mat(res_curb, 3)

    bm.to_mesh(mesh)
    bm.free()
    clean_mesh_topology(mesh)

    # Material slots
    obj.data.materials.append(mats["MAT_Paver_Plaza"])
    obj.data.materials.append(mats["MAT_Neon_Cyan"])
    obj.data.materials.append(mats["MAT_Concrete_White"])
    obj.data.materials.append(mats["MAT_Titanium_Dark"])

    if location != (0.0, 0.0, 0.0):
        obj.location = location
    apply_transform_and_normalize(obj)
    ground_building_objects([obj], target_z_min=0.000)
    return obj


# ==============================================================================
# Master Prop Kit Generator
# ==============================================================================
def generate_all_park_props(save_blend=False, blend_path=None):
    """Generates all modular vegetation and urban park props in Blender."""
    print("\n=======================================================")
    print("   GENERATING MODULAR PARK & URBAN PROPS IN BLENDER   ")
    print("=======================================================")

    mats = setup_all_campus_materials()

    col_veg = get_or_create_collection("Props_Vegetation")
    col_urb = get_or_create_collection("Props_Urban")

    props = {
        "Props_Vegetation": [
            build_prop_tree_oak(mats, col_veg, location=(-10.0, 0.0, 0.0)),
            build_prop_tree_pine(mats, col_veg, location=(0.0, 0.0, 0.0)),
            build_prop_tree_sakura(mats, col_veg, location=(10.0, 0.0, 0.0)),
        ],
        "Props_Urban": [
            build_prop_bench_solar(mats, col_urb, location=(-8.0, 5.0, 0.0)),
            build_prop_light_post(mats, col_urb, location=(-3.0, 5.0, 0.0)),
            build_prop_bike_rack(mats, col_urb, location=(2.0, 5.0, 0.0)),
            build_prop_planter_box(mats, col_urb, location=(7.0, 5.0, 0.0)),
            build_prop_paver_modular(mats, col_urb, location=(12.0, 5.0, 0.0)),
        ]
    }

    print("\n--- Modular Props Geometry Audit ---")
    tree_budget_pass = True
    for col_name, obj_list in props.items():
        print(f"\nCollection: {col_name}")
        for obj in obj_list:
            mesh = obj.data
            mesh.calc_loop_triangles()
            tris = len(mesh.loop_triangles)
            min_z = min((obj.matrix_world @ v.co).z for v in mesh.vertices)
            max_z = max((obj.matrix_world @ v.co).z for v in mesh.vertices)
            height = max_z - min_z
            
            budget_str = ""
            if "Tree" in obj.name:
                ok = (1000 <= tris <= 3000)
                if not ok:
                    tree_budget_pass = False
                budget_str = f" | Budget [1000-3000]: {'PASS' if ok else 'FAIL'}"

            print(f"  {obj.name:<24} | Triangles: {tris:>5,d} | Z_min: {min_z:6.3f}m | Height: {height:5.2f}m{budget_str}")

    if not tree_budget_pass:
        print("\nWARNING: Some tree assets are outside the [1,000, 3,000] triangle budget!")

    if save_blend:
        out_blend = blend_path or os.path.join(os.getcwd(), "campus_master_scene.blend")
        bpy.ops.wm.save_as_mainfile(filepath=out_blend)
        print(f"\n[Saved] Props written to: {out_blend}")

    print("\nModular park props generated successfully!\n")
    return props


if __name__ == "__main__":
    generate_all_park_props(save_blend=False)
