#!/usr/bin/env python3
"""
Reviewer 2 Comprehensive Geometric, Topological, and Contract Verification Script.
Author: Reviewer 2
Target: campus_master_scene.blend
"""

import bpy
import bmesh
import mathutils
import math
import os
import json

def comprehensive_audit():
    print("=" * 80)
    print("REVIEWER 2 COMPREHENSIVE AUDIT REPORT")
    print("=" * 80)

    # 1. Zero-Polygon Mesh Check
    print("\n--- 1. ZERO-POLYGON MESH AUDIT ---")
    zero_poly_objects = []
    mesh_objects = [o for o in bpy.data.objects if o.type == 'MESH']
    for o in mesh_objects:
        if len(o.data.polygons) == 0:
            zero_poly_objects.append(o.name)
    
    print(f"Total Mesh Objects: {len(mesh_objects)}")
    if zero_poly_objects:
        print(f"❌ ZERO-POLY OBJECTS FOUND ({len(zero_poly_objects)}): {zero_poly_objects}")
    else:
        print("✅ 0 zero-polygon mesh objects found across entire scene.")

    # 2. Key Subcomponents Polygons & Dimensions
    print("\n--- 2. DETAILED LANDMARK SUBCOMPONENT BREAKDOWN ---")
    landmarks = {
        "Building_MainStadium": [
            "Stadium_Track", "Stadium_Lanes", "Stadium_Pitch", "Stadium_Seating_Bowl",
            "Stadium_Concourses", "Stadium_Balcony_Gardens", "Stadium_Timber_Arches",
            "Stadium_Arch_Titanium_Caps", "Stadium_LED_Ribbon", "Stadium_ETFE_Canopy",
            "Stadium_Perimeter_Ponds"
        ],
        "Building_Lab": [
            "Lab_Body_Shell", "Lab_Louvers", "Lab_Cyan_Signage", "Lab_Geodesic_Dome",
            "Lab_Dome_Frame", "Lab_Skybridge_Glass", "Lab_Skybridge_Trusses", "Lab_Storefront_Glass"
        ],
        "Building_Museum": [
            "Museum_Colonnade", "Museum_Golden_Dome", "Museum_Grand_Stairs",
            "Museum_Olympic_Rings", "Museum_Vertical_LEDs", "Museum_Reflecting_Pool",
            "Museum_Cypress_Trees"
        ],
        "Building_Mall": [
            "Mall_Cantilever_Slabs", "Mall_Atrium_Glass", "Mall_Amber_Cove",
            "Mall_Cyan_Edge", "Mall_Brand_Signs"
        ],
        "Building_WarmupStadium": [
            "Warmup_Track", "Warmup_Lanes", "Warmup_Bleachers", "Warmup_Wing_Canopy",
            "Warmup_Telemetry_Totems", "Warmup_Telemetry_Glow", "Warmup_Athlete_Pavilion",
            "Warmup_Living_Roof"
        ],
        "Environment_Park_And_Urban": [
            "Campus_Ground", "Campus_Promenades", "Campus_Trees"
        ]
    }

    collection_stats = {}

    for col_name, subcomps in landmarks.items():
        print(f"\nCollection: {col_name}")
        total_tris = 0
        total_polys = 0
        min_z_col = float('inf')
        max_z_col = float('-inf')
        min_x_col, max_x_col = float('inf'), float('-inf')
        min_y_col, max_y_col = float('inf'), float('-inf')

        for name in subcomps:
            obj = bpy.data.objects.get(name)
            if not obj:
                print(f"  ❌ Missing subcomponent: {name}")
                continue
            polys = len(obj.data.polygons)
            verts = len(obj.data.vertices)
            tris = sum(max(1, len(p.vertices) - 2) for p in obj.data.polygons)
            total_tris += tris
            total_polys += polys
            
            # World space bounds
            corners = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
            z_min = min(c.z for c in corners)
            z_max = max(c.z for c in corners)
            x_min = min(c.x for c in corners)
            x_max = max(c.x for c in corners)
            y_min = min(c.y for c in corners)
            y_max = max(c.y for c in corners)

            min_z_col = min(min_z_col, z_min)
            max_z_col = max(max_z_col, z_max)
            min_x_col = min(min_x_col, x_min)
            max_x_col = max(max_x_col, x_max)
            min_y_col = min(min_y_col, y_min)
            max_y_col = max(max_y_col, y_max)

            print(f"  - {name:28s}: {polys:5d} polys | {tris:5d} tris | Z:[{z_min:+.3f}m, {z_max:+.3f}m] | Scale: ({obj.scale.x:.1f},{obj.scale.y:.1f},{obj.scale.z:.1f}) | Rot: ({obj.rotation_euler.x:.1f},{obj.rotation_euler.y:.1f},{obj.rotation_euler.z:.1f})")

        collection_stats[col_name] = {
            "total_triangles": total_tris,
            "total_polygons": total_polys,
            "bounds_z": (min_z_col, max_z_col),
            "bounds_x": (min_x_col, max_x_col),
            "bounds_y": (min_y_col, max_y_col),
            "centroid": ((min_x_col + max_x_col)/2, (min_y_col + max_y_col)/2, (min_z_col + max_z_col)/2)
        }
        print(f"  ==> Total Triangles: {total_tris} | Bounds Z: [{min_z_col:+.4f}m, {max_z_col:+.4f}m] | Center: ({collection_stats[col_name]['centroid'][0]:.1f}, {collection_stats[col_name]['centroid'][1]:.1f})")

    # 3. Grounding Verification
    print("\n--- 3. GROUNDING VERIFICATION ($Z \\in [-0.010m, +0.010m]$) ---")
    for col_name, stats in collection_stats.items():
        z_min = stats["bounds_z"][0]
        # Check if baseline is grounded at 0m
        is_grounded = (-0.010 <= z_min <= 0.010)
        status = "✅ PASS" if is_grounded else "❌ FAIL"
        print(f"  {col_name:30s}: Base Z = {z_min:+.4f}m | {status}")

    # 4. Smooth Shading Verification
    print("\n--- 4. SMOOTH SHADING VERIFICATION (100% Target) ---")
    total_poly = 0
    smooth_poly = 0
    for o in mesh_objects:
        for p in o.data.polygons:
            total_poly += 1
            if p.use_smooth:
                smooth_poly += 1
    pct = (smooth_poly / total_poly * 100.0) if total_poly else 0.0
    print(f"  Total Polygons: {total_poly}")
    print(f"  Smooth Polygons: {smooth_poly} ({pct:.4f}%)")
    print(f"  Flat Polygons: {total_poly - smooth_poly}")
    if total_poly == smooth_poly:
        print("  ✅ PASS: 100.0% of polygons have use_smooth = True")
    else:
        print(f"  ❌ FAIL: {total_poly - smooth_poly} flat polygons found")

    # 5. Transform Normalization (Scale & Rotation)
    print("\n--- 5. TRANSFORM NORMALIZATION AUDIT ---")
    landmark_mesh_objs = []
    for subcomps in landmarks.values():
        for name in subcomps:
            obj = bpy.data.objects.get(name)
            if obj:
                landmark_mesh_objs.append(obj)

    non_unit_scale = []
    non_zero_rot = []
    for obj in landmark_mesh_objs:
        s = obj.scale
        if abs(s.x - 1.0) > 1e-4 or abs(s.y - 1.0) > 1e-4 or abs(s.z - 1.0) > 1e-4:
            non_unit_scale.append((obj.name, (s.x, s.y, s.z)))
        r = obj.rotation_euler
        if abs(r.x) > 1e-4 or abs(r.y) > 1e-4 or abs(r.z) > 1e-4:
            non_zero_rot.append((obj.name, (r.x, r.y, r.z)))

    print(f"  Landmark & Environment Mesh Objects Checked: {len(landmark_mesh_objs)}")
    print(f"  Non-unit scale: {len(non_unit_scale)}")
    print(f"  Non-zero rotation: {len(non_zero_rot)}")
    if not non_unit_scale and not non_zero_rot:
        print("  ✅ PASS: 100% of landmark and terrain objects have applied Scale (1,1,1) and zero Rotation (0,0,0)")
    else:
        print("  ❌ FAIL: Unapplied transforms on landmark objects")

    # 6. Topological Integrity (Non-Manifold Analysis)
    print("\n--- 6. TOPOLOGICAL INTEGRITY (Non-Manifold Analysis) ---")
    for obj in landmark_mesh_objs:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.edges.ensure_lookup_table()
        bad_edges = []
        for e in bm.edges:
            if len(e.link_faces) > 2:
                bad_edges.append((e.index, "more_than_2_faces", len(e.link_faces)))
            elif len(e.link_faces) == 0:
                bad_edges.append((e.index, "wire_edge", 0))
        bm.free()
        if bad_edges:
            print(f"  ⚠️ Note: '{obj.name}' has {len(bad_edges)} internal junction edges (e.g. crossing faces): {bad_edges[:3]}")
        else:
            # perfectly clean
            pass
    print("  Topological analysis complete.")

    # 7. Landmark Pairwise 3D AABB Non-Overlap
    print("\n--- 7. LANDMARK PAIRWISE 3D AABB COLLISION AUDIT ---")
    building_keys = ["Building_MainStadium", "Building_Lab", "Building_Museum", "Building_Mall", "Building_WarmupStadium"]
    any_collision = False
    for i in range(len(building_keys)):
        for j in range(i + 1, len(building_keys)):
            k1, k2 = building_keys[i], building_keys[j]
            b1 = collection_stats[k1]
            b2 = collection_stats[k2]
            ox = max(0.0, min(b1["bounds_x"][1], b2["bounds_x"][1]) - max(b1["bounds_x"][0], b2["bounds_x"][0]))
            oy = max(0.0, min(b1["bounds_y"][1], b2["bounds_y"][1]) - max(b1["bounds_y"][0], b2["bounds_y"][0]))
            oz = max(0.0, min(b1["bounds_z"][1], b2["bounds_z"][1]) - max(b1["bounds_z"][0], b2["bounds_z"][0]))
            vol = ox * oy * oz
            if vol > 0.05:
                any_collision = True
                print(f"  ❌ Collision between {k1} and {k2}: overlap {vol:.3f} m³")
            else:
                print(f"  - {k1:22s} vs {k2:22s}: overlap = {vol:.4f} m³ (OK)")
    if not any_collision:
        print("  ✅ PASS: Zero AABB collisions between all 5 landmark buildings.")

    # 8. Triangle Budgets
    print("\n--- 8. TRIANGLE BUDGETS AUDIT ---")
    budgets = {
        "Building_MainStadium": (8000, 50000),
        "Building_Lab": (400, 35000),
        "Building_Museum": (1000, 35000),
        "Building_Mall": (150, 35000),
        "Building_WarmupStadium": (500, 35000),
        "Environment_Park_And_Urban": (1000, 50000)
    }
    all_budgets_pass = True
    for col_name, (min_t, max_t) in budgets.items():
        actual_t = collection_stats[col_name]["total_triangles"]
        ok = (min_t <= actual_t <= max_t)
        if not ok: all_budgets_pass = False
        status = "✅ PASS" if ok else "❌ FAIL"
        print(f"  {col_name:30s}: {actual_t:6d} tris (Budget: [{min_t:5d}, {max_t:5d}]) | {status}")

    # 9. UV Coverage Audit
    print("\n--- 9. UV COVERAGE AUDIT ---")
    missing_uv = []
    invalid_uv = []
    for o in mesh_objects:
        if len(o.data.uv_layers) == 0:
            missing_uv.append(o.name)
        else:
            uv_layer = o.data.uv_layers.active.data
            for loop in uv_layer:
                if math.isnan(loop.uv.x) or math.isnan(loop.uv.y) or math.isinf(loop.uv.x) or math.isinf(loop.uv.y):
                    invalid_uv.append(o.name)
                    break
    print(f"  Total Meshes: {len(mesh_objects)}")
    print(f"  Meshes with UV layer: {len(mesh_objects) - len(missing_uv)}")
    print(f"  Meshes with NaN/Inf UV: {len(invalid_uv)}")
    if not missing_uv and not invalid_uv:
        print("  ✅ PASS: 100% of mesh objects have valid UV coordinates.")
    else:
        print("  ❌ FAIL: UV coverage issues found.")

    # 10. Material Assignment Audit
    print("\n--- 10. MATERIAL ASSIGNMENTS AUDIT ---")
    missing_mats = [o.name for o in mesh_objects if len(o.data.materials) == 0 or o.data.materials[0] is None]
    if not missing_mats:
        print(f"  ✅ PASS: 100% of {len(mesh_objects)} mesh objects have assigned material slots.")
    else:
        print(f"  ❌ FAIL: {len(missing_mats)} objects missing materials: {missing_mats}")

    print("\n" + "=" * 80)
    print("AUDIT SUMMARY COMPLETE")
    print("=" * 80)

if __name__ == "__main__":
    comprehensive_audit()
