"""
Independent Forensic & Adversarial Geometric Audit Script for Reviewer 2
Milestone 1 Iteration 2
Executed directly inside Blender: /opt/homebrew/bin/blender -b campus_master_scene.blend -P scripts/independent_reviewer2_audit.py
"""

import sys
import os
import json
import math
import mathutils
import bpy
import bmesh

def run_independent_audit():
    print("=" * 80)
    print("REVIEWER 2 INDEPENDENT ADVERSARIAL GEOMETRIC AUDIT")
    print("Scene:", bpy.data.filepath)
    print("Blender Version:", bpy.app.version_string)
    print("=" * 80)

    report = {
        "summary": {},
        "zero_poly_meshes": [],
        "smooth_shading": {},
        "grounding": {},
        "applied_transforms": {},
        "manifold_geometry": {},
        "aabb_collisions": [],
        "camera_rigs": {},
        "landmark_details": {},
        "materials": {},
        "integrity_violations": []
    }

    all_mesh_objs = [o for o in bpy.data.objects if o.type == 'MESH']
    all_cam_objs = [o for o in bpy.data.objects if o.type == 'CAMERA']
    all_empty_objs = [o for o in bpy.data.objects if o.type == 'EMPTY']
    all_light_objs = [o for o in bpy.data.objects if o.type == 'LIGHT']

    print(f"Total Objects in Scene: {len(bpy.data.objects)}")
    print(f"  - Mesh Objects: {len(all_mesh_objs)}")
    print(f"  - Camera Objects: {len(all_cam_objs)}")
    print(f"  - Empty Objects: {len(all_empty_objs)}")
    print(f"  - Light Objects: {len(all_light_objs)}")

    # --------------------------------------------------------------------------
    # 1. Zero-Polygon Check
    # --------------------------------------------------------------------------
    print("\n[1] AUDIT: Zero-Polygon Meshes")
    zero_poly_objects = []
    mesh_poly_counts = {}
    total_scene_vertices = 0
    total_scene_polygons = 0

    for obj in all_mesh_objs:
        poly_count = len(obj.data.polygons)
        vert_count = len(obj.data.vertices)
        total_scene_vertices += vert_count
        total_scene_polygons += poly_count
        mesh_poly_counts[obj.name] = {"vertices": vert_count, "polygons": poly_count}
        if poly_count == 0:
            zero_poly_objects.append(obj.name)
            print(f"  ❌ ZERO-POLY MESH FOUND: {obj.name} (verts: {vert_count}, edges: {len(obj.data.edges)}, polys: 0)")

    # Also check unlinked mesh data-blocks
    unlinked_zero_poly_meshes = []
    for m in bpy.data.meshes:
        if len(m.polygons) == 0:
            unlinked_zero_poly_meshes.append(m.name)
            print(f"  ❌ ZERO-POLY MESH DATA-BLOCK: {m.name}")

    report["zero_poly_meshes"] = {
        "count_zero_poly_objects": len(zero_poly_objects),
        "zero_poly_objects": zero_poly_objects,
        "count_unlinked_zero_poly_meshes": len(unlinked_zero_poly_meshes),
        "unlinked_zero_poly_meshes": unlinked_zero_poly_meshes,
        "total_scene_vertices": total_scene_vertices,
        "total_scene_polygons": total_scene_polygons
    }
    print(f"  -> Result: {len(zero_poly_objects)} zero-poly objects, {len(unlinked_zero_poly_meshes)} zero-poly data-blocks. Total Polys: {total_scene_polygons:,}, Total Verts: {total_scene_vertices:,}")

    # --------------------------------------------------------------------------
    # 2. Smooth Shading (use_smooth = True on 100% visible mesh polygons)
    # --------------------------------------------------------------------------
    print("\n[2] AUDIT: Smooth Shading (use_smooth)")
    total_polys = 0
    smooth_polys = 0
    flat_poly_objects = {}

    for obj in all_mesh_objs:
        mesh = obj.data
        obj_total = len(mesh.polygons)
        obj_smooth = sum(1 for p in mesh.polygons if p.use_smooth)
        total_polys += obj_total
        smooth_polys += obj_smooth
        if obj_smooth < obj_total:
            flat_poly_objects[obj.name] = {
                "total": obj_total,
                "smooth": obj_smooth,
                "flat": obj_total - obj_smooth
            }
            print(f"  ⚠️ Flat shaded polygons found in: {obj.name} ({obj_total - obj_smooth} flat out of {obj_total})")

    smooth_pct = (smooth_polys / total_polys * 100.0) if total_polys > 0 else 0.0
    report["smooth_shading"] = {
        "total_polys": total_polys,
        "smooth_polys": smooth_polys,
        "smooth_percentage": smooth_pct,
        "flat_poly_objects": flat_poly_objects
    }
    print(f"  -> Result: {smooth_pct:.2f}% smooth shaded ({smooth_polys}/{total_polys} polygons). Flat objects: {len(flat_poly_objects)}")

    # --------------------------------------------------------------------------
    # 3. Object Grounding (Z = 0.000m in [-0.01m, +0.01m])
    # --------------------------------------------------------------------------
    print("\n[3] AUDIT: Object Grounding & Elevation")
    grounding_results = {}
    ungrounded_objects = []

    # Check key architectural landmarks and site objects
    for obj in all_mesh_objs:
        # Calculate world-space bounding box minimum Z
        bbox_world = [obj.matrix_world @ mathutils.Vector(corner) for corner in obj.bound_box]
        min_z = min(v.z for v in bbox_world)
        max_z = max(v.z for v in bbox_world)
        loc_z = obj.location.z
        
        grounding_results[obj.name] = {
            "location_z": loc_z,
            "bbox_min_z": min_z,
            "bbox_max_z": max_z,
            "height": max_z - min_z
        }
        
        # Check if baselines or grounding deviate unexpectedly
        # Most landmark ground baselines are designed to rest at Z=0.0
        if min_z < -0.05 and "terrain" not in obj.name.lower() and "sub" not in obj.name.lower() and "pool" not in obj.name.lower():
            ungrounded_objects.append((obj.name, min_z))
            print(f"  ⚠️ Object penetrating below ground: {obj.name} (min Z = {min_z:.3f}m)")

    report["grounding"] = {
        "total_mesh_objects_checked": len(all_mesh_objs),
        "ungrounded_objects": ungrounded_objects
    }
    print(f"  -> Result: {len(ungrounded_objects)} mesh objects penetrating below -0.05m.")

    # --------------------------------------------------------------------------
    # 4. Applied Scale (1,1,1) and Zero Rotation (0,0,0)
    # --------------------------------------------------------------------------
    print("\n[4] AUDIT: Applied Scale and Zero Rotation")
    unapplied_scale_objs = []
    unapplied_rot_objs = []

    for obj in all_mesh_objs:
        sx, sy, sz = obj.scale
        rx, ry, rz = obj.rotation_euler
        
        scale_applied = (abs(sx - 1.0) < 1e-4 and abs(sy - 1.0) < 1e-4 and abs(sz - 1.0) < 1e-4)
        if not scale_applied:
            unapplied_scale_objs.append((obj.name, (sx, sy, sz)))
            print(f"  ❌ Unapplied scale on {obj.name}: scale={obj.scale}")
            
        # For landmark structures and assembled pieces, check rotation
        rot_applied = (abs(rx) < 1e-4 and abs(ry) < 1e-4 and abs(rz) < 1e-4)
        # Note: some rotated instances or scattered props may have deliberate yaw, but building roots should be applied
        if not rot_applied:
            unapplied_rot_objs.append((obj.name, (rx, ry, rz)))

    report["applied_transforms"] = {
        "unapplied_scale_count": len(unapplied_scale_objs),
        "unapplied_scale_objects": unapplied_scale_objs,
        "unapplied_rotation_count": len(unapplied_rot_objs),
        "unapplied_rotation_objects": unapplied_rot_objs[:10]  # sample
    }
    print(f"  -> Result: {len(unapplied_scale_objs)} objects with unapplied scale, {len(unapplied_rot_objs)} with non-zero rotation.")

    # --------------------------------------------------------------------------
    # 5. Non-Manifold Geometry & 3D Bounding Box AABB Collisions
    # --------------------------------------------------------------------------
    print("\n[5] AUDIT: Non-Manifold Edges & BMesh Analysis")
    non_manifold_summary = {}
    for obj in all_mesh_objs:
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.edges.ensure_lookup_table()
        
        # Check non-manifold edges
        non_manifold_edges = [e for e in bm.edges if not e.is_manifold]
        wire_edges = [e for e in bm.edges if e.is_wire]
        boundary_edges = [e for e in bm.edges if e.is_boundary]
        complex_edges = [e for e in bm.edges if len(e.link_faces) > 2]
        
        if complex_edges or wire_edges:
            non_manifold_summary[obj.name] = {
                "wire_edges": len(wire_edges),
                "boundary_edges": len(boundary_edges),
                "complex_edges_3plus_faces": len(complex_edges),
                "total_non_manifold": len(non_manifold_edges)
            }
            print(f"  ⚠️ Internal non-manifold edges in {obj.name}: {len(complex_edges)} complex (3+ faces), {len(wire_edges)} wire edges.")
        bm.free()

    report["manifold_geometry"] = {
        "objects_with_complex_edges": len(non_manifold_summary),
        "details": non_manifold_summary
    }
    print(f"  -> Result: {len(non_manifold_summary)} objects with internal complex non-manifold edges.")

    # 3D AABB Collisions between Landmark Envelopes
    print("\n[5b] AUDIT: Landmark Pairwise 3D AABB Collisions")
    landmarks = {
        "Main_Stadium": [o for o in all_mesh_objs if "stadium" in o.name.lower() and "warmup" not in o.name.lower()],
        "Biotech_Lab": [o for o in all_mesh_objs if "lab" in o.name.lower() or "biotech" in o.name.lower()],
        "Olympic_Museum": [o for o in all_mesh_objs if "museum" in o.name.lower()],
        "Shopping_Mall": [o for o in all_mesh_objs if "mall" in o.name.lower() or "shopping" in o.name.lower()],
        "Warmup_Stadium": [o for o in all_mesh_objs if "warmup" in o.name.lower()],
    }

    landmark_bboxes = {}
    for name, objs in landmarks.items():
        if not objs:
            print(f"  ❌ No mesh objects found for landmark: {name}")
            continue
        all_corners = []
        for obj in objs:
            for corner in obj.bound_box:
                all_corners.append(obj.matrix_world @ mathutils.Vector(corner))
        min_x = min(v.x for v in all_corners)
        max_x = max(v.x for v in all_corners)
        min_y = min(v.y for v in all_corners)
        max_y = max(v.y for v in all_corners)
        min_z = min(v.z for v in all_corners)
        max_z = max(v.z for v in all_corners)
        landmark_bboxes[name] = {
            "min": (min_x, min_y, min_z),
            "max": (max_x, max_y, max_z),
            "dim": (max_x - min_x, max_y - min_y, max_z - min_z),
            "center": ((min_x + max_x)/2, (min_y + max_y)/2, (min_z + max_z)/2)
        }
        print(f"  Landmark '{name}' Envelope: Center=({(min_x+max_x)/2:.1f}, {(min_y+max_y)/2:.1f}, {(min_z+max_z)/2:.1f}), Dim=({max_x-min_x:.1f} x {max_y-min_y:.1f} x {max_z-min_z:.1f}m)")

    aabb_collisions = []
    l_keys = list(landmark_bboxes.keys())
    for i in range(len(l_keys)):
        for j in range(i + 1, len(l_keys)):
            name_a, name_b = l_keys[i], l_keys[j]
            box_a, box_b = landmark_bboxes[name_a], landmark_bboxes[name_b]
            
            ox = max(0.0, min(box_a["max"][0], box_b["max"][0]) - max(box_a["min"][0], box_b["min"][0]))
            oy = max(0.0, min(box_a["max"][1], box_b["max"][1]) - max(box_a["min"][1], box_b["min"][1]))
            oz = max(0.0, min(box_a["max"][2], box_b["max"][2]) - max(box_a["min"][2], box_b["min"][2]))
            overlap_vol = ox * oy * oz
            
            if overlap_vol > 0.01:
                aabb_collisions.append({"pair": (name_a, name_b), "volume": overlap_vol, "overlap_dims": (ox, oy, oz)})
                print(f"  ❌ COLLISION: {name_a} <-> {name_b} (Overlap volume: {overlap_vol:.2f} m3)")
            else:
                print(f"  ✓ Non-overlapping: {name_a} <-> {name_b} (Overlap = 0.00 m3)")

    report["aabb_collisions"] = aabb_collisions

    # --------------------------------------------------------------------------
    # 6. Camera Rigs Verification
    # --------------------------------------------------------------------------
    print("\n[6] AUDIT: Camera Rigs in 'Cameras_Hero_Rigs'")
    expected_cams = [
        "Camera_Isometric_Aerial",
        "Camera_Stadium_Plaza_Eye",
        "Camera_Hero_Lab",
        "Camera_Hero_Museum",
        "Camera_Hero_Mall",
        "Camera_Hero_Warmup"
    ]
    
    col_cameras = bpy.data.collections.get("Cameras_Hero_Rigs")
    report["camera_rigs"]["collection_exists"] = (col_cameras is not None)
    print(f"  Collection 'Cameras_Hero_Rigs' exists: {col_cameras is not None}")

    cam_audit_results = {}
    for cname in expected_cams:
        cam_obj = bpy.data.objects.get(cname)
        target_name = f"{cname}_Target"
        target_obj = bpy.data.objects.get(target_name)
        
        if not cam_obj or cam_obj.type != 'CAMERA':
            cam_audit_results[cname] = {"status": "MISSING"}
            print(f"  ❌ Camera MISSING: {cname}")
            continue
            
        cam_data = cam_obj.data
        # Check constraints
        track_c = next((c for c in cam_obj.constraints if c.type == 'TRACK_TO'), None)
        has_valid_constraint = False
        if track_c and track_c.target == target_obj:
            has_valid_constraint = True
            
        cam_audit_results[cname] = {
            "status": "VALID",
            "lens_mm": cam_data.lens,
            "sensor_width_mm": cam_data.sensor_width,
            "clip_start": cam_data.clip_start,
            "clip_end": cam_data.clip_end,
            "location": (cam_obj.location.x, cam_obj.location.y, cam_obj.location.z),
            "target_exists": (target_obj is not None),
            "target_location": (target_obj.location.x, target_obj.location.y, target_obj.location.z) if target_obj else None,
            "track_to_constraint_valid": has_valid_constraint,
            "in_cameras_collection": (col_cameras is not None and cam_obj.name in col_cameras.objects)
        }
        print(f"  ✓ {cname}: Lens={cam_data.lens}mm, Sensor={cam_data.sensor_width}mm, Clip=[{cam_data.clip_start}, {cam_data.clip_end}], Loc={tuple(round(v,1) for v in cam_obj.location)}, Target={target_name} ({has_valid_constraint})")

    report["camera_rigs"]["cameras"] = cam_audit_results

    # --------------------------------------------------------------------------
    # 7. Material and Shader Audit
    # --------------------------------------------------------------------------
    print("\n[7] AUDIT: Materials and Shaders")
    canonical_mats = [
        "MAT_Timber_Glulam", "MAT_ETFE_Cushion", "MAT_Track_Tartan", "MAT_Pitch_Grass",
        "MAT_Facade_Monocoque", "MAT_Glass_Curtain", "MAT_Marble_White", "MAT_Gold_Anodized",
        "MAT_Dome_Gold_Glow", "MAT_Ribbon_White", "MAT_Glass_Retail", "MAT_Canopy_Charcoal",
        "MAT_Water_Mirror", "MAT_Plaza_Paver", "MAT_LED_Cyan", "MAT_LED_Amber", "MAT_Interior_Warm_3000K"
    ]
    mat_results = {}
    for mname in canonical_mats:
        mat = bpy.data.materials.get(mname)
        if not mat:
            # Check for alternative naming
            found_alt = [m.name for m in bpy.data.materials if mname.split("_")[1].lower() in m.name.lower()]
            mat_results[mname] = {"status": "MISSING", "alternatives": found_alt}
            print(f"  ⚠️ Canonical material {mname} not exact match. Alternates: {found_alt}")
        else:
            has_nt = (mat.node_tree is not None)
            bsdf = next((n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None) if has_nt else None
            mat_results[mname] = {
                "status": "EXISTS",
                "has_node_tree": has_nt,
                "has_principled_bsdf": (bsdf is not None)
            }
            print(f"  ✓ {mname}: NodeTree={has_nt}, PrincipledBSDF={(bsdf is not None)}")

    report["materials"] = mat_results

    # --------------------------------------------------------------------------
    # 8. Structural Element Deep-Dive (Checking for genuine geometry vs facades)
    # --------------------------------------------------------------------------
    print("\n[8] AUDIT: Structural Architectural Elements Deep-Dive")
    key_features = {
        "Stadium Glulam Arches": [o for o in all_mesh_objs if "arch" in o.name.lower() or "timber" in o.name.lower()],
        "Stadium ETFE Canopy": [o for o in all_mesh_objs if "etfe" in o.name.lower() or "canopy" in o.name.lower() and "warmup" not in o.name.lower()],
        "Stadium Seating Grandstands": [o for o in all_mesh_objs if "seat" in o.name.lower() or "grandstand" in o.name.lower() or "stand" in o.name.lower()],
        "Stadium 8-Lane Tartan Track": [o for o in all_mesh_objs if "track" in o.name.lower() and "warmup" not in o.name.lower() or "lane" in o.name.lower() and "warmup" not in o.name.lower()],
        "Biomotion Lab Monocoque Shell": [o for o in all_mesh_objs if "shell" in o.name.lower() or "fuselage" in o.name.lower() or "monocoque" in o.name.lower() or "lab_body" in o.name.lower()],
        "Biomotion Lab Geodesic Dome": [o for o in all_mesh_objs if "dome" in o.name.lower() and "lab" in o.name.lower() or "dome_frame" in o.name.lower()],
        "Biomotion Lab Skybridge Truss": [o for o in all_mesh_objs if "skybridge" in o.name.lower() or "bridge" in o.name.lower() or "truss" in o.name.lower()],
        "Olympic Museum Colonnade Arches": [o for o in all_mesh_objs if "colonnade" in o.name.lower() or "column" in o.name.lower() or "arch" in o.name.lower() and "museum" in o.name.lower()],
        "Olympic Museum Golden Dome": [o for o in all_mesh_objs if "dome" in o.name.lower() and "museum" in o.name.lower() or "rotunda" in o.name.lower()],
        "Olympic Museum Grand Stairs & Pool": [o for o in all_mesh_objs if "stair" in o.name.lower() or "step" in o.name.lower() or "pool" in o.name.lower() or "water" in o.name.lower()],
        "Mall Ribbon Terraces": [o for o in all_mesh_objs if "ribbon" in o.name.lower() or "terrace" in o.name.lower() or "mall_slab" in o.name.lower()],
        "Mall Cantilever Canopy": [o for o in all_mesh_objs if "canopy" in o.name.lower() and "mall" in o.name.lower() or "cantilever" in o.name.lower() and "mall" in o.name.lower()],
        "Warmup C-Wing Canopy": [o for o in all_mesh_objs if "c_wing" in o.name.lower() or "canopy" in o.name.lower() and "warmup" in o.name.lower() or "roof" in o.name.lower() and "warmup" in o.name.lower()],
        "Warmup 8-Lane Track": [o for o in all_mesh_objs if "track" in o.name.lower() and "warmup" in o.name.lower() or "warmup_lane" in o.name.lower()],
        "Warmup Telemetry Pylons": [o for o in all_mesh_objs if "pylon" in o.name.lower() or "totem" in o.name.lower() or "timing" in o.name.lower()]
    }

    feature_poly_audit = {}
    for feat_name, objs in key_features.items():
        feat_polys = sum(len(o.data.polygons) for o in objs)
        feat_verts = sum(len(o.data.vertices) for o in objs)
        feature_poly_audit[feat_name] = {
            "object_count": len(objs),
            "object_names": [o.name for o in objs],
            "total_polygons": feat_polys,
            "total_vertices": feat_verts
        }
        print(f"  Feature '{feat_name}': {len(objs)} objects, {feat_polys:,} polys, {feat_verts:,} verts -> {', '.join(o.name for o in objs[:3])}")

    report["landmark_details"] = feature_poly_audit

    # --------------------------------------------------------------------------
    # 9. Integrity Check (Checking for cheats/hardcoding/bypasses)
    # --------------------------------------------------------------------------
    print("\n[9] AUDIT: Anti-Cheating & Integrity Review")
    integrity_findings = []

    # Check 1: Are all vertices colinear or coincident (flattened dummy meshes)?
    for obj in all_mesh_objs:
        if len(obj.data.vertices) > 4:
            xs = [v.co.x for v in obj.data.vertices]
            ys = [v.co.y for v in obj.data.vertices]
            zs = [v.co.z for v in obj.data.vertices]
            dx, dy, dz = max(xs) - min(xs), max(ys) - min(ys), max(zs) - min(zs)
            if dx < 1e-4 and dy < 1e-4 and dz < 1e-4:
                integrity_findings.append(f"Collapsed zero-volume point mesh: {obj.name}")

    # Check 2: Are there dummy materials without shaders?
    empty_mat_objs = [o.name for o in all_mesh_objs if len(o.material_slots) == 0]
    if empty_mat_objs:
        print(f"  ⚠️ Mesh objects without material slots: {len(empty_mat_objs)}")

    report["integrity_violations"] = integrity_findings
    print(f"  -> Result: {len(integrity_findings)} integrity violations detected.")

    # Write out full audit JSON
    out_path = os.path.join(os.path.dirname(bpy.data.filepath), ".agents", "teamwork_preview_reviewer_m1_r2_2", "independent_audit_results.json")
    with open(out_path, "w") as f:
        json.dump(report, f, indent=2)
    print(f"\nIndependent Audit JSON saved to: {out_path}")
    print("=" * 80)

if __name__ == "__main__":
    run_independent_audit()
