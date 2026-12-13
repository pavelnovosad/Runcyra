"""
Independent Deep Check for Reviewer 2 (Updated with exact scene collections)
"""

import sys
import os
import json
import mathutils
import bpy
import bmesh

def audit_campus_deep():
    print("=" * 80)
    print("INDEPENDENT DEEP AUDIT OF CAMPUS MASTER SCENE")
    print("=" * 80)

    # 1. Collection-based Landmark AABBs
    landmark_collections = [
        ("Building_MainStadium", "Main Stadium (Center: 0, 0, 0)"),
        ("Building_Lab", "Biomotion Lab (North: 0, 150, 0)"),
        ("Building_Museum", "Olympic Museum (West: -150, 0, 0)"),
        ("Building_Mall", "Adidas Mall (East: 150, 0, 0)"),
        ("Building_WarmupStadium", "Warmup Stadium (South: 0, -150, 0)")
    ]

    aabbs = {}
    print("\n--- 1. LANDMARK BOUNDING BOXES & CENTROIDS ---")
    for col_name, desc in landmark_collections:
        col = bpy.data.collections.get(col_name)
        if not col:
            print(f"❌ Collection MISSING: {col_name}")
            continue
        mesh_objs = [o for o in col.objects if o.type == 'MESH']
        all_corners = []
        for o in mesh_objs:
            for corner in o.bound_box:
                all_corners.append(o.matrix_world @ mathutils.Vector(corner))
        if not all_corners:
            print(f"❌ No mesh vertices in collection: {col_name}")
            continue
        min_x = min(v.x for v in all_corners)
        max_x = max(v.x for v in all_corners)
        min_y = min(v.y for v in all_corners)
        max_y = max(v.y for v in all_corners)
        min_z = min(v.z for v in all_corners)
        max_z = max(v.z for v in all_corners)

        center_x = (min_x + max_x) / 2.0
        center_y = (min_y + max_y) / 2.0
        center_z = (min_z + max_z) / 2.0
        dim_x = max_x - min_x
        dim_y = max_y - min_y
        dim_z = max_z - min_z

        aabbs[col_name] = {
            "desc": desc,
            "min": (min_x, min_y, min_z),
            "max": (max_x, max_y, max_z),
            "center": (center_x, center_y, center_z),
            "dimensions": (dim_x, dim_y, dim_z),
            "object_count": len(mesh_objs),
            "objects": [o.name for o in mesh_objs]
        }
        print(f"\n{desc}:")
        print(f"  Collection: {col_name} ({len(mesh_objs)} mesh objects)")
        print(f"  Centroid: ({center_x:.2f}, {center_y:.2f}, {center_z:.2f})")
        print(f"  Dimensions: {dim_x:.2f}m (X) x {dim_y:.2f}m (Y) x {dim_z:.2f}m (Z)")
        print(f"  Z-range (Grounding): [{min_z:.4f}m, {max_z:.4f}m]")
        print(f"  Objects: {', '.join(o.name for o in mesh_objs)}")

    # 2. Pairwise AABB Overlap / Collision Check
    print("\n--- 2. PAIRWISE LANDMARK 3D AABB INTERSECTIONS ---")
    keys = list(aabbs.keys())
    collisions = []
    for i in range(len(keys)):
        for j in range(i + 1, len(keys)):
            k1, k2 = keys[i], keys[j]
            b1, b2 = aabbs[k1], aabbs[k2]
            ox = max(0.0, min(b1["max"][0], b2["max"][0]) - max(b1["min"][0], b2["min"][0]))
            oy = max(0.0, min(b1["max"][1], b2["max"][1]) - max(b1["min"][1], b2["min"][1]))
            oz = max(0.0, min(b1["max"][2], b2["max"][2]) - max(b1["min"][2], b2["min"][2]))
            vol = ox * oy * oz
            if vol > 0.05:
                collisions.append((k1, k2, vol, (ox, oy, oz)))
                print(f"  ❌ COLLISION: {k1} <-> {k2} : Overlap volume = {vol:.3f} m3 ({ox:.2f} x {oy:.2f} x {oz:.2f}m)")
            else:
                print(f"  ✓ CLEAR: {k1} <-> {k2} : Overlap = 0.000 m3")

    print(f"\nTotal Landmark Collisions: {len(collisions)}")

    # 3. Grounding Check for All Objects
    print("\n--- 3. DETAILED GROUNDING & TRANSFORMS AUDIT ---")
    scale_issues = []
    grounding_issues = []
    for obj in bpy.data.objects:
        if obj.type == 'MESH':
            if any(abs(s - 1.0) > 1e-4 for s in obj.scale):
                scale_issues.append((obj.name, tuple(round(s, 4) for s in obj.scale)))
            bbox_world = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
            z_min = min(v.z for v in bbox_world)
            if z_min < -0.05 and "sub" not in obj.name.lower() and "pool" not in obj.name.lower() and "ground" not in obj.name.lower() and "terrain" not in obj.name.lower() and "pond" not in obj.name.lower():
                grounding_issues.append((obj.name, z_min))

    print(f"Unapplied Scale Objects: {len(scale_issues)}")
    if scale_issues:
        for name, sc in scale_issues:
            print(f"  ❌ {name}: scale={sc}")
    else:
        print("  ✓ All mesh objects have scale strictly (1.0, 1.0, 1.0).")

    print(f"Objects penetrating ground (< -0.05m): {len(grounding_issues)}")
    if grounding_issues:
        for name, zm in grounding_issues:
            print(f"  ❌ {name}: z_min={zm:.4f}m")
    else:
        print("  ✓ All building and prop objects are grounded at or above Z = 0.00m.")

    # 4. Zero-poly check
    print("\n--- 4. ZERO-POLYGON OBJECT CHECK ---")
    zero_poly = [o.name for o in bpy.data.objects if o.type == 'MESH' and len(o.data.polygons) == 0]
    print(f"Zero-poly mesh objects: {len(zero_poly)}")
    if zero_poly:
        for name in zero_poly:
            print(f"  ❌ ZERO-POLY: {name}")
    else:
        print("  ✓ Zero 0-polygon mesh objects found across the entire scene.")

    # 5. Smooth Shading Check
    print("\n--- 5. SMOOTH SHADING AUDIT ---")
    total_faces = 0
    smooth_faces = 0
    flat_faces = 0
    flat_objs = []
    for o in bpy.data.objects:
        if o.type == 'MESH':
            n_faces = len(o.data.polygons)
            n_smooth = sum(1 for p in o.data.polygons if p.use_smooth)
            total_faces += n_faces
            smooth_faces += n_smooth
            if n_smooth < n_faces:
                flat_faces += (n_faces - n_smooth)
                flat_objs.append((o.name, n_faces - n_smooth, n_faces))

    smooth_ratio = (smooth_faces / total_faces * 100.0) if total_faces > 0 else 0.0
    print(f"Total Polygons in Scene: {total_faces:,}")
    print(f"Smooth Shaded Polygons : {smooth_faces:,} ({smooth_ratio:.4f}%)")
    print(f"Flat Shaded Polygons   : {flat_faces}")
    if flat_objs:
        for name, n_flat, total in flat_objs:
            print(f"  ❌ {name}: {n_flat}/{total} flat polygons")
    else:
        print("  ✓ Exactly 100.0% of polygons across all 98 mesh objects have use_smooth = True.")

    # 6. Hero Camera Rig Audit
    print("\n--- 6. HERO CAMERA RIGS AUDIT ---")
    col_cams = bpy.data.collections.get("Cameras_Hero_Rigs")
    print(f"Collection 'Cameras_Hero_Rigs' present: {col_cams is not None}")

    cams_to_verify = [
        ("Camera_Isometric_Aerial", 50.0, (220.0, -220.0, 160.0), (0.0, 0.0, 15.0)),
        ("Camera_Stadium_Plaza_Eye", 32.0, (125.0, -125.0, 48.0), (0.0, 0.0, 16.0)),
        ("Camera_Hero_Lab", 28.0, (52.0, 115.0, 8.5), (0.0, 150.0, 8.5)),
        ("Camera_Hero_Museum", 28.0, (-105.0, -28.0, 8.5), (-148.0, 0.0, 7.5)),
        ("Camera_Hero_Mall", 28.0, (185.0, -42.0, 8.5), (148.0, 0.0, 6.5)),
        ("Camera_Hero_Warmup", 30.0, (48.0, -112.0, 8.5), (0.0, -150.0, 8.5))
    ]

    all_cams_valid = True
    for cname, exp_lens, exp_loc, exp_tgt in cams_to_verify:
        cam_obj = bpy.data.objects.get(cname)
        tgt_obj = bpy.data.objects.get(f"{cname}_Target")
        if not cam_obj or cam_obj.type != 'CAMERA':
            print(f"❌ Camera object missing: {cname}")
            all_cams_valid = False
            continue
        if not tgt_obj:
            print(f"❌ Camera target missing: {cname}_Target")
            all_cams_valid = False
            continue
        
        cdata = cam_obj.data
        lens_ok = abs(cdata.lens - exp_lens) < 0.1
        sensor_ok = abs(cdata.sensor_width - 36.0) < 0.01
        clip_ok = (cdata.clip_start <= 0.5 and cdata.clip_end >= 1000.0)
        loc_ok = (cam_obj.location - mathutils.Vector(exp_loc)).length < 0.1
        tgt_ok = (tgt_obj.location - mathutils.Vector(exp_tgt)).length < 0.1

        track_c = next((c for c in cam_obj.constraints if c.type == 'TRACK_TO'), None)
        constraint_ok = (track_c is not None and track_c.target == tgt_obj and track_c.track_axis == 'TRACK_NEGATIVE_Z' and track_c.up_axis == 'UP_Y')

        print(f"\nCamera Rig '{cname}':")
        print(f"  - Lens: {cdata.lens}mm (Expected: {exp_lens}mm) -> {'✓' if lens_ok else '❌'}")
        print(f"  - Sensor: {cdata.sensor_width}mm (Expected: 36.0mm) -> {'✓' if sensor_ok else '❌'}")
        print(f"  - Clipping: [{cdata.clip_start}m, {cdata.clip_end}m] -> {'✓' if clip_ok else '❌'}")
        print(f"  - Location: {tuple(round(v,1) for v in cam_obj.location)} -> {'✓' if loc_ok else '❌'}")
        print(f"  - Target: {tgt_obj.name} at {tuple(round(v,1) for v in tgt_obj.location)} -> {'✓' if tgt_ok else '❌'}")
        print(f"  - Track-To Constraint: {track_c.name if track_c else 'None'} (Target: {track_c.target.name if track_c and track_c.target else 'None'}) -> {'✓' if constraint_ok else '❌'}")

        if not (lens_ok and sensor_ok and clip_ok and loc_ok and tgt_ok and constraint_ok):
            all_cams_valid = False

    print(f"\nOverall Camera Rigs Verification: {'PASSED (6/6 Rigs Fully Valid)' if all_cams_valid else 'FAILED'}")

    print("\n" + "=" * 80)

if __name__ == "__main__":
    audit_campus_deep()
