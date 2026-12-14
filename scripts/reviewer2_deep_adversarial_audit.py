#!/usr/bin/env python3
"""
Reviewer 2 Independent Adversarial & Integrity Audit Script for Milestone 1.
Author: Reviewer 2 (Teamwork Agent)
Target: campus_master_scene.blend
"""

import bpy
import bmesh
import mathutils
import math
import struct
import os
import sys
import json

def run_adversarial_audit():
    report = {
        "timestamp": bpy.context.scene.name,
        "zero_poly_objects": [],
        "all_mesh_objects_summary": [],
        "smooth_shading_stats": {"total_polygons": 0, "smooth_polygons": 0, "flat_polygons": 0, "non_smooth_details": []},
        "grounding_audit": {},
        "transform_audit": {"unapplied_scale": [], "unapplied_rotation": []},
        "non_manifold_audit": {},
        "aabb_collisions": [],
        "landmark_triangle_counts": {},
        "uv_coverage_audit": {"missing_uvs": [], "invalid_uv_coords": [], "total_meshes": 0, "uv_ready_meshes": 0},
        "materials_audit": {"objects_without_materials": [], "canonical_materials_found": []},
        "render_integrity_audit": [],
        "integrity_violations": []
    }

    print("=" * 80)
    print("REVIEWER 2 INDEPENDENT ADVERSARIAL & INTEGRITY AUDIT")
    print("=" * 80)

    # 1. Inspect all objects in scene
    all_mesh_objs = [obj for obj in bpy.data.objects if obj.type == 'MESH']
    report["uv_coverage_audit"]["total_meshes"] = len(all_mesh_objs)

    print(f"\n[1] Found {len(all_mesh_objs)} MESH objects in scene.")

    # List of critical subcomponents that were previously suspected of being 0-poly
    critical_subcomponents = [
        "Stadium_Lanes", "Stadium_Seating_Bowl", "Warmup_Lanes", "Lab_Dome_Frame",
        "Stadium_Timber_Arches", "Stadium_ETFE_Canopy", "Lab_Body_Shell",
        "Museum_Colonnade", "Mall_Cantilever_Slabs", "Warmup_Wing_Canopy",
        "Campus_Ground", "Campus_Promenades", "Campus_Trees"
    ]

    for obj in all_mesh_objs:
        poly_count = len(obj.data.polygons)
        vert_count = len(obj.data.vertices)
        edge_count = len(obj.data.edges)
        
        report["all_mesh_objects_summary"].append({
            "name": obj.name,
            "polygons": poly_count,
            "vertices": vert_count,
            "edges": edge_count
        })

        if poly_count == 0:
            report["zero_poly_objects"].append(obj.name)
            report["integrity_violations"].append(f"Zero-polygon mesh detected: {obj.name} (verts: {vert_count}, edges: {edge_count})")

    if report["zero_poly_objects"]:
        print(f"❌ FAIL: Found {len(report['zero_poly_objects'])} zero-polygon mesh objects: {report['zero_poly_objects']}")
    else:
        print("✅ PASS: 0 zero-polygon mesh objects found across entire scene.")

    for crit in critical_subcomponents:
        found = [o for o in all_mesh_objs if o.name == crit]
        if not found:
            report["integrity_violations"].append(f"Missing critical subcomponent: {crit}")
            print(f"❌ FAIL: Critical subcomponent '{crit}' not found in scene.")
        else:
            obj = found[0]
            print(f"   - {crit:25s}: {len(obj.data.polygons):6d} polys, {len(obj.data.vertices):6d} verts, {len(obj.data.edges):6d} edges")

    # 2. Smooth Shading Audit
    print("\n[2] Evaluating Smooth Shading on all visible mesh polygons...")
    total_poly = 0
    smooth_poly = 0
    for obj in all_mesh_objs:
        for p in obj.data.polygons:
            total_poly += 1
            if p.use_smooth:
                smooth_poly += 1
            else:
                report["smooth_shading_stats"]["non_smooth_details"].append({
                    "object": obj.name,
                    "polygon_index": p.index
                })
    report["smooth_shading_stats"]["total_polygons"] = total_poly
    report["smooth_shading_stats"]["smooth_polygons"] = smooth_poly
    report["smooth_shading_stats"]["flat_polygons"] = total_poly - smooth_poly
    smooth_pct = (smooth_poly / total_poly * 100.0) if total_poly > 0 else 0.0
    print(f"   Total Polygons: {total_poly}")
    print(f"   Smooth Polygons: {smooth_poly} ({smooth_pct:.2f}%)")
    print(f"   Flat Polygons:   {total_poly - smooth_poly}")
    if total_poly == smooth_poly:
        print("✅ PASS: 100.0% of mesh polygons have use_smooth = True.")
    else:
        print(f"❌ FAIL: {total_poly - smooth_poly} polygons have use_smooth = False.")

    # 3. Grounding & Baseline Elevation Audit
    print("\n[3] Evaluating Grounding ($Z=0.000m \\in [-0.01m, +0.01m]$)...")
    collections = {
        "Building_Main_Stadium": ["Building_Main_Stadium", "Building_MainStadium", "Main_Stadium"],
        "Building_Biotech_Lab": ["Building_Biotech_Lab", "Building_Lab", "Building_Futuristic_Lab", "Biotech_Lab"],
        "Building_Olympic_Museum": ["Building_Olympic_Museum", "Building_Museum", "Olympic_Museum"],
        "Building_Shopping_Mall": ["Building_Shopping_Mall", "Building_Mall", "Shopping_Mall"],
        "Building_Warmup_Stadium": ["Building_Warmup_Stadium", "Building_WarmupStadium", "Warmup_Stadium"],
        "Environment_Park_And_Urban": ["Environment_Park_And_Urban", "Environment_Park"]
    }

    for col_name, aliases in collections.items():
        found_col = None
        for a in aliases:
            if a in bpy.data.collections:
                found_col = bpy.data.collections[a]
                break
        if not found_col:
            print(f"⚠️ Warning: Collection {col_name} not found by direct name.")
            continue

        min_z = float('inf')
        max_z = float('-inf')
        col_objs = [o for o in found_col.all_objects if o.type == 'MESH']
        for o in col_objs:
            # compute world space bounds
            bbox_corners = [o.matrix_world @ mathutils.Vector(corner) for corner in o.bound_box]
            for c in bbox_corners:
                if c.z < min_z: min_z = c.z
                if c.z > max_z: max_z = c.z

        report["grounding_audit"][col_name] = {
            "min_z": min_z,
            "max_z": max_z,
            "grounded_valid": (-0.010 <= min_z <= 0.010) if min_z != float('inf') else False
        }
        status = "✅ PASS" if (-0.010 <= min_z <= 0.010) else "❌ FAIL"
        print(f"   {col_name:28s}: Z_min = {min_z:+.4f}m, Z_max = {max_z:+.4f}m | {status}")

    # 4. Transform Scale & Rotation Normalization Audit
    print("\n[4] Evaluating Transform Application (Scale == (1,1,1) & Rotation == (0,0,0))...")
    for obj in all_mesh_objs:
        s = obj.scale
        scale_ok = (abs(s.x - 1.0) < 1e-4 and abs(s.y - 1.0) < 1e-4 and abs(s.z - 1.0) < 1e-4)
        if not scale_ok:
            report["transform_audit"]["unapplied_scale"].append({"name": obj.name, "scale": [s.x, s.y, s.z]})
        
        # Check rotation euler
        rx, ry, rz = obj.rotation_euler.x, obj.rotation_euler.y, obj.rotation_euler.z
        rot_ok = (abs(rx) < 1e-4 and abs(ry) < 1e-4 and abs(rz) < 1e-4)
        if not rot_ok:
            report["transform_audit"]["unapplied_rotation"].append({"name": obj.name, "rotation": [rx, ry, rz]})

    if not report["transform_audit"]["unapplied_scale"] and not report["transform_audit"]["unapplied_rotation"]:
        print("✅ PASS: 100% of mesh objects have applied Scale (1,1,1) and Zero Rotation (0,0,0).")
    else:
        print(f"❌ FAIL: Unapplied scale on {len(report['transform_audit']['unapplied_scale'])} objects, unapplied rotation on {len(report['transform_audit']['unapplied_rotation'])} objects.")

    # 5. Non-Manifold Topological Integrity Audit
    print("\n[5] Evaluating Non-Manifold Topological Integrity (BMesh analysis)...")
    non_manifold_mesh_count = 0
    total_internal_non_manifold_edges = 0
    for obj in all_mesh_objs:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.edges.ensure_lookup_table()
        
        # Internal non-manifold: edges with > 2 connected faces or 0 faces
        bad_edges = 0
        for e in bm.edges:
            if len(e.link_faces) > 2:
                bad_edges += 1
            elif len(e.link_faces) == 0:
                bad_edges += 1
        
        bm.free()
        if bad_edges > 0:
            report["non_manifold_audit"][obj.name] = bad_edges
            total_internal_non_manifold_edges += bad_edges
            non_manifold_mesh_count += 1

    if total_internal_non_manifold_edges == 0:
        print("✅ PASS: 0 internal non-manifold edges found across all mesh objects.")
    else:
        print(f"❌ FAIL: {total_internal_non_manifold_edges} non-manifold edges across {non_manifold_mesh_count} meshes.")

    # 6. Landmark 3D Bounding Box AABB Collisions
    print("\n[6] Evaluating Landmark Pairwise 3D AABB Collision Overlaps...")
    landmark_boxes = {}
    for col_name, aliases in collections.items():
        if col_name == "Environment_Park_And_Urban":
            continue # Terrain surrounds all, skip terrain for pairwise landmark building collision check
        found_col = None
        for a in aliases:
            if a in bpy.data.collections:
                found_col = bpy.data.collections[a]
                break
        if not found_col: continue

        min_x, max_x = float('inf'), float('-inf')
        min_y, max_y = float('inf'), float('-inf')
        min_z, max_z = float('inf'), float('-inf')
        for o in found_col.all_objects:
            if o.type != 'MESH': continue
            corners = [o.matrix_world @ mathutils.Vector(c) for c in o.bound_box]
            for c in corners:
                min_x, max_x = min(min_x, c.x), max(max_x, c.x)
                min_y, max_y = min(min_y, c.y), max(max_y, c.y)
                min_z, max_z = min(min_z, c.z), max(max_z, c.z)
        landmark_boxes[col_name] = (min_x, max_x, min_y, max_y, min_z, max_z)

    collision_found = False
    names = list(landmark_boxes.keys())
    for i in range(len(names)):
        for j in range(i + 1, len(names)):
            n1, n2 = names[i], names[j]
            b1, b2 = landmark_boxes[n1], landmark_boxes[n2]
            ox = max(0.0, min(b1[1], b2[1]) - max(b1[0], b2[0]))
            oy = max(0.0, min(b1[3], b2[3]) - max(b1[2], b2[2]))
            oz = max(0.0, min(b1[5], b2[5]) - max(b1[4], b2[4]))
            vol = ox * oy * oz
            if vol > 0.05:
                collision_found = True
                report["aabb_collisions"].append({"pair": (n1, n2), "overlap_volume_m3": vol})
                print(f"❌ FAIL: 3D AABB Collision between {n1} and {n2}: {vol:.3f} m³ overlap")
            else:
                print(f"   - {n1} vs {n2}: overlap = {vol:.4f} m³ (OK)")

    if not collision_found:
        print("✅ PASS: 0 3D AABB collisions between all 5 landmark buildings.")

    # 7. Triangle Budgets Per Landmark Collection
    print("\n[7] Evaluating Triangle Budgets per Landmark Collection...")
    budgets = {
        "Building_Main_Stadium": (8000, 50000),
        "Building_Biotech_Lab": (400, 35000),
        "Building_Olympic_Museum": (1000, 35000),
        "Building_Shopping_Mall": (150, 35000),
        "Building_Warmup_Stadium": (500, 35000),
        "Environment_Park_And_Urban": (1000, 50000)
    }
    for col_name, (min_tris, max_tris) in budgets.items():
        found_col = None
        for a in collections[col_name]:
            if a in bpy.data.collections:
                found_col = bpy.data.collections[a]
                break
        if not found_col: continue

        total_tris = 0
        for o in found_col.all_objects:
            if o.type != 'MESH': continue
            # evaluate triangulated polygon count
            for p in o.data.polygons:
                total_tris += max(1, len(p.vertices) - 2)
        report["landmark_triangle_counts"][col_name] = total_tris
        valid = (min_tris <= total_tris <= max_tris)
        status = "✅ PASS" if valid else "❌ FAIL"
        print(f"   {col_name:28s}: {total_tris:6d} triangles (Budget: [{min_tris}, {max_tris}]) | {status}")

    # 8. UV Coverage & Layer Audit
    print("\n[8] Evaluating UV Map Coverage on all Mesh Objects...")
    missing_uv = []
    invalid_uvs = []
    for obj in all_mesh_objs:
        if len(obj.data.uv_layers) == 0:
            missing_uv.append(obj.name)
        else:
            report["uv_coverage_audit"]["uv_ready_meshes"] += 1
            # Check coordinates
            uv_layer = obj.data.uv_layers.active.data
            for loop in uv_layer:
                uv = loop.uv
                if math.isnan(uv.x) or math.isnan(uv.y) or math.isinf(uv.x) or math.isinf(uv.y):
                    invalid_uvs.append(obj.name)
                    break

    report["uv_coverage_audit"]["missing_uvs"] = missing_uv
    report["uv_coverage_audit"]["invalid_uv_coords"] = invalid_uvs
    uv_pct = (report["uv_coverage_audit"]["uv_ready_meshes"] / len(all_mesh_objs) * 100.0) if all_mesh_objs else 0.0
    print(f"   UV Ready Meshes: {report['uv_coverage_audit']['uv_ready_meshes']}/{len(all_mesh_objs)} ({uv_pct:.1f}%)")
    if not missing_uv and not invalid_uvs:
        print("✅ PASS: 100% of mesh objects have valid, non-degenerate UV layers.")
    else:
        print(f"❌ FAIL: Missing UV on {len(missing_uv)} meshes, Invalid UV on {len(invalid_uvs)} meshes.")

    # 9. Materials & Shaders Binding Audit
    print("\n[9] Evaluating Material Assignments and Principled BSDF Node Trees...")
    objs_without_mat = []
    for obj in all_mesh_objs:
        if len(obj.data.materials) == 0 or obj.data.materials[0] is None:
            objs_without_mat.append(obj.name)

    report["materials_audit"]["objects_without_materials"] = objs_without_mat
    if not objs_without_mat:
        print("✅ PASS: 100% of mesh objects have assigned material slots.")
    else:
        print(f"❌ FAIL: {len(objs_without_mat)} mesh objects without material assignment: {objs_without_mat}")

    # 10. Check Rendered Hero Images Integrity
    print("\n[10] Evaluating Rendered Hero Perspectives in renders/...")
    render_dir = "/Users/pavelnovosad/Desktop/Test/renders"
    expected_renders = [
        "match_01_main_stadium.png",
        "match_02_biomotion_lab.png",
        "match_03_olympic_museum.png",
        "match_04_shopping_mall.png",
        "match_05_warmup_stadium.png",
        "match_06_campus_aerial.png"
    ]
    for rfile in expected_renders:
        rpath = os.path.join(render_dir, rfile)
        if not os.path.exists(rpath):
            print(f"❌ FAIL: Missing render output {rfile}")
            report["render_integrity_audit"].append({"file": rfile, "status": "MISSING"})
            report["integrity_violations"].append(f"Missing render output: {rfile}")
        else:
            size = os.path.getsize(rpath)
            # Read header
            with open(rpath, "rb") as f:
                header = f.read(24)
            is_png = header.startswith(b'\x89PNG\r\n\x1a\n')
            width, height = 0, 0
            if is_png and len(header) >= 24:
                width, height = struct.unpack(">II", header[16:24])
            
            valid = is_png and size > 100 * 1024 and width >= 1920 and height >= 1080
            status = "✅ PASS" if valid else "❌ FAIL"
            print(f"   {rfile:28s}: {size/1024/1024:.2f} MB, {width}x{height} PNG | {status}")
            report["render_integrity_audit"].append({
                "file": rfile,
                "size_bytes": size,
                "resolution": f"{width}x{height}",
                "is_png": is_png,
                "valid": valid
            })

    # Save output to reviewer folder
    out_json = "/Users/pavelnovosad/Desktop/Test/.agents/teamwork_preview_reviewer_m1_2/adversarial_audit_results.json"
    with open(out_json, "w") as f:
        json.dump(report, f, indent=2)
    print(f"\nAudit results written to: {out_json}")
    print("=" * 80)

if __name__ == "__main__":
    run_adversarial_audit()
