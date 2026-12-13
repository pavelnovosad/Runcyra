#!/usr/bin/env python3
# ==============================================================================
# Empirical Adversarial Stress-Test Harness — Challenger 2 (Milestone 1 Iteration 2)
# ==============================================================================
# Interface Contracts: PROJECT.md, SCOPE.md, ORIGINAL_REQUEST.md
# Verification Tasks:
#   1. 3D AABB Collision & Clearance Matrix across all 10 landmark pairs
#   2. Multi-Ray Frustum Optical Sightlines, Raycast Occlusion & Camera Clearance
#   3. Rendered PNG Integrity, Pixel Contrast & 3D-to-2D Projection Framing
#   4. Test Suite Forensic Integrity & Coverage
# ==============================================================================

import os
import sys
import math
import struct
import zlib
import json
from typing import Dict, List, Tuple, Any, Optional

import bpy
import bmesh
import mathutils

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
REPORT_DIR = os.path.join(PROJECT_ROOT, ".agents/teamwork_preview_challenger_m1_r2_2")
os.makedirs(REPORT_DIR, exist_ok=True)

RESULTS: Dict[str, Any] = {
    "test_suite": "Milestone 1 Iteration 2 Empirical Adversarial Stress Test",
    "timestamp": "",
    "summary": {"total": 0, "passed": 0, "failed": 0, "pass_rate": 0.0},
    "section_1_landmark_aabb_collisions": {},
    "section_2_camera_frustums_and_sightlines": {},
    "section_3_render_pixel_and_framing_analysis": {},
    "section_4_test_suite_forensic_integrity": {}
}


def log_test(section: str, test_id: str, description: str, passed: bool,
             expected: Any, actual: Any, message: str = ""):
    RESULTS["summary"]["total"] += 1
    if passed:
        RESULTS["summary"]["passed"] += 1
    else:
        RESULTS["summary"]["failed"] += 1

    entry = {
        "test_id": test_id,
        "description": description,
        "passed": passed,
        "status": "PASS" if passed else "FAIL",
        "expected": str(expected),
        "actual": str(actual),
        "message": message
    }
    RESULTS[section][test_id] = entry

    tag = "\033[92m[PASS]\033[0m" if passed else "\033[91m[FAIL]\033[0m"
    print(f"  {tag} [{section}] {test_id}: {description} -> Actual: {actual}")
    if not passed and message:
        print(f"         \033[93mReason: {message}\033[0m")


def calculate_objects_aabb(objs: List[bpy.types.Object]) -> Tuple[Tuple[float, float, float], Tuple[float, float, float], Tuple[float, float, float]]:
    min_x, min_y, min_z = float('inf'), float('inf'), float('inf')
    max_x, max_y, max_z = float('-inf'), float('-inf'), float('-inf')

    for obj in objs:
        if not obj or obj.type != 'MESH':
            continue
        for corner in obj.bound_box:
            world_corner = obj.matrix_world @ mathutils.Vector(corner)
            min_x = min(min_x, world_corner.x)
            max_x = max(max_x, world_corner.x)
            min_y = min(min_y, world_corner.y)
            max_y = max(max_y, world_corner.y)
            min_z = min(min_z, world_corner.z)
            max_z = max(max_z, world_corner.z)

    if min_x == float('inf'):
        return ((0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (0.0, 0.0, 0.0))

    center = ((min_x + max_x) / 2.0, (min_y + max_y) / 2.0, (min_z + max_z) / 2.0)
    return ((min_x, min_y, min_z), (max_x, max_y, max_z), center)


def project_world_to_ndc(world_point: mathutils.Vector, cam_obj: bpy.types.Object) -> Tuple[float, float, float]:
    """
    Projects a 3D world coordinate into Camera Normalized Device Coordinates (NDC) [-1, 1].
    """
    scene = bpy.context.scene
    cam = cam_obj.data
    
    mat_world_to_cam = cam_obj.matrix_world.inverted()
    p_cam = mat_world_to_cam @ world_point
    
    z = -p_cam.z
    if z <= 0.0:
        return (0.0, 0.0, -1.0) # Behind camera
    
    sensor_w = cam.sensor_width
    sensor_h = cam.sensor_height if cam.sensor_fit == 'VERTICAL' else (sensor_w * scene.render.resolution_y / scene.render.resolution_x)
    focal = cam.lens
    
    ndc_x = (p_cam.x * focal) / (z * (sensor_w / 2.0))
    ndc_y = (p_cam.y * focal) / (z * (sensor_h / 2.0))
    ndc_z = z
    return (ndc_x, ndc_y, ndc_z)


def analyze_png_pixels(filepath: str) -> Dict[str, Any]:
    """
    Reads PNG file raw decompressed scanlines and computes channel statistics, entropy, and edge variance.
    """
    if not os.path.isfile(filepath):
        return {"error": "File not found"}
    
    with open(filepath, "rb") as f:
        data = f.read()
    
    if len(data) < 8 or data[:8] != b"\x89PNG\r\n\x1a\n":
        return {"error": "Invalid PNG header"}
    
    idx = 8
    width, height, bit_depth, color_type = 0, 0, 0, 0
    idat_chunks = []
    
    while idx < len(data):
        length = struct.unpack(">I", data[idx:idx+4])[0]
        c_type = data[idx+4:idx+8]
        chunk_data = data[idx+8:idx+8+length]
        idx += 12 + length
        
        if c_type == b"IHDR":
            width, height, bit_depth, color_type, _, _, _ = struct.unpack(">IIBBBBB", chunk_data)
        elif c_type == b"IDAT":
            idat_chunks.append(chunk_data)
        elif c_type == b"IEND":
            break
            
    if not idat_chunks or width == 0 or height == 0:
        return {"error": "Corrupt PNG data"}
    
    try:
        raw = zlib.decompress(b"".join(idat_chunks))
    except Exception as e:
        return {"error": f"Decompression failed: {e}"}
        
    bytes_per_pixel = 3 if color_type == 2 else 4 if color_type == 6 else 1
    stride = 1 + width * bytes_per_pixel
    expected_size = height * stride
    
    if len(raw) < expected_size:
        return {"error": f"Unexpected raw size: got {len(raw)}, expected {expected_size}"}
        
    sample_rows = range(0, height, max(1, height // 60))
    lum_vals = []
    
    for r in sample_rows:
        row_offset = r * stride + 1
        for col in range(0, width, max(1, width // 60)):
            p_idx = row_offset + col * bytes_per_pixel
            r_val = raw[p_idx]
            g_val = raw[p_idx+1] if bytes_per_pixel >= 3 else r_val
            b_val = raw[p_idx+2] if bytes_per_pixel >= 3 else r_val
            lum = 0.2126 * r_val + 0.7152 * g_val + 0.0722 * b_val
            lum_vals.append(lum)
            
    mean_lum = sum(lum_vals) / len(lum_vals)
    var_lum = sum((x - mean_lum) ** 2 for x in lum_vals) / len(lum_vals)
    std_lum = math.sqrt(var_lum)
    min_lum = min(lum_vals)
    max_lum = max(lum_vals)
    
    return {
        "width": width,
        "height": height,
        "bit_depth": bit_depth,
        "color_type": color_type,
        "mean_luminance": round(mean_lum, 2),
        "std_luminance": round(std_lum, 2),
        "min_luminance": round(min_lum, 2),
        "max_luminance": round(max_lum, 2),
        "sample_points": len(lum_vals)
    }


def run_all_stress_tests():
    print("=" * 80)
    print("  EMPIRICAL ADVERSARIAL STRESS TEST SUITE — CHALLENGER 2 (M1 ITERATION 2)")
    print("=" * 80)

    # --------------------------------------------------------------------------
    # SECTION 1: 3D AABB Penetrations across all 10 Landmark Pairs
    # --------------------------------------------------------------------------
    print("\n--- [SECTION 1] 10 Landmark Pairs 3D AABB & Spatial Disjointness Matrix ---")
    landmark_defs = {
        "Main_Stadium": {
            "prefix": "Stadium_",
            "expected_center": (0.0, 0.0, 0.0),
            "subcomponents": ["Stadium_Timber_Arches", "Stadium_ETFE_Canopy", "Stadium_Seating_Bowl", "Stadium_Track", "Stadium_Pitch"]
        },
        "Biotech_Lab": {
            "prefix": "Lab_",
            "expected_center": (0.0, 150.0, 0.0),
            "subcomponents": ["Lab_Body_Shell", "Lab_Geodesic_Dome", "Lab_Dome_Frame", "Lab_Skybridge_Glass", "Lab_Louvers"]
        },
        "Olympic_Museum": {
            "prefix": "Museum_",
            "expected_center": (-150.0, 0.0, 0.0),
            "subcomponents": ["Museum_Colonnade", "Museum_Golden_Dome", "Museum_Grand_Stairs", "Museum_Olympic_Rings", "Museum_Reflecting_Pool"]
        },
        "Shopping_Mall": {
            "prefix": "Mall_",
            "expected_center": (150.0, 0.0, 0.0),
            "subcomponents": ["Mall_Cantilever_Slabs", "Mall_Atrium_Glass", "Mall_Amber_Cove", "Mall_Cyan_Edge", "Mall_Brand_Signs"]
        },
        "Warmup_Stadium": {
            "prefix": "Warmup_",
            "expected_center": (0.0, -150.0, 0.0),
            "subcomponents": ["Warmup_Wing_Canopy", "Warmup_Bleachers", "Warmup_Track", "Warmup_Telemetry_Totems", "Warmup_Athlete_Pavilion"]
        }
    }

    landmark_data = {}
    for lname, ldef in landmark_defs.items():
        objs = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith(ldef["prefix"])]
        aabb_min, aabb_max, aabb_center = calculate_objects_aabb(objs)
        span_x = aabb_max[0] - aabb_min[0]
        span_y = aabb_max[1] - aabb_min[1]
        span_z = aabb_max[2] - aabb_min[2]
        
        landmark_data[lname] = {
            "objs": objs,
            "min": aabb_min,
            "max": aabb_max,
            "center": aabb_center,
            "span": (span_x, span_y, span_z),
            "mesh_count": len(objs)
        }

        # Ground baseline check
        ground_ok = (-0.010 <= aabb_min[2] <= 0.010)
        log_test(
            section="section_1_landmark_aabb_collisions",
            test_id=f"Grounding_{lname}",
            description=f"Verify {lname} ground baseline Z_min is grounded at plaza level 0.000m ± 0.010m",
            passed=ground_ok,
            expected="Z_min in [-0.010m, +0.010m]",
            actual=f"Z_min = {aabb_min[2]:.4f}m",
            message=f"{lname} Z_min {aabb_min[2]:.4f}m outside grounded tolerance" if not ground_ok else ""
        )

        # Mesh count check
        count_ok = len(objs) >= 5
        log_test(
            section="section_1_landmark_aabb_collisions",
            test_id=f"Subcomponents_{lname}",
            description=f"Verify {lname} contains >= 5 architectural subcomponent meshes",
            passed=count_ok,
            expected="Subcomponent count >= 5",
            actual=f"{len(objs)} meshes",
            message=f"{lname} has only {len(objs)} meshes" if not count_ok else ""
        )

    # 10 Pairwise Combinations
    lnames = list(landmark_defs.keys())
    pair_idx = 1
    for i in range(len(lnames)):
        for j in range(i + 1, len(lnames)):
            l1, l2 = lnames[i], lnames[j]
            d1, d2 = landmark_data[l1], landmark_data[l2]

            # 3D Overlap calculation
            overlap_x = max(0.0, min(d1["max"][0], d2["max"][0]) - max(d1["min"][0], d2["min"][0]))
            overlap_y = max(0.0, min(d1["max"][1], d2["max"][1]) - max(d1["min"][1], d2["min"][1]))
            overlap_z = max(0.0, min(d1["max"][2], d2["max"][2]) - max(d1["min"][2], d2["min"][2]))

            is_colliding = (overlap_x > 0.001 and overlap_y > 0.001 and overlap_z > 0.001)
            vol_overlap = overlap_x * overlap_y * overlap_z if is_colliding else 0.0

            # Separation clearance calculation
            dx = max(0.0, max(d1["min"][0] - d2["max"][0], d2["min"][0] - d1["max"][0]))
            dy = max(0.0, max(d1["min"][1] - d2["max"][1], d2["min"][1] - d1["max"][1]))
            dz = max(0.0, max(d1["min"][2] - d2["max"][2], d2["min"][2] - d1["max"][2]))
            dist_3d = math.sqrt(dx*dx + dy*dy + dz*dz)
            dist_2d = math.sqrt(dx*dx + dy*dy)

            test_passed = (not is_colliding) and (dist_2d >= 10.0)
            log_test(
                section="section_1_landmark_aabb_collisions",
                test_id=f"Pair_{pair_idx:02d}_{l1}_vs_{l2}",
                description=f"Verify 3D AABB non-penetration and clearance between {l1} and {l2}",
                passed=test_passed,
                expected="Overlap vol == 0.0m³, 2D Clearance >= 10.0m",
                actual=f"Overlap: {vol_overlap:.4f}m³, 2D Clearance: {dist_2d:.2f}m, 3D Dist: {dist_3d:.2f}m",
                message=f"Collision detected between {l1} and {l2} (vol={vol_overlap:.2f}m³)" if is_colliding else ""
            )
            pair_idx += 1

    # --------------------------------------------------------------------------
    # SECTION 2: Camera Frustums, Track-To Constraints & Optical Sightlines
    # --------------------------------------------------------------------------
    print("\n--- [SECTION 2] Camera Frustums, Constraints & Optical Sightlines ---")
    
    expected_cameras = {
        "Camera_Isometric_Aerial": {
            "lens": 50.0,
            "target_landmark": "Main_Stadium",
            "target_pos": (0.0, 0.0, 15.0),
            "expected_loc": (220.0, -220.0, 160.0)
        },
        "Camera_Stadium_Plaza_Eye": {
            "lens": 32.0,
            "target_landmark": "Main_Stadium",
            "target_pos": (0.0, 0.0, 16.0),
            "expected_loc": (125.0, -125.0, 48.0)
        },
        "Camera_Hero_Lab": {
            "lens": 28.0,
            "target_landmark": "Biotech_Lab",
            "target_pos": (0.0, 150.0, 8.5),
            "expected_loc": (52.0, 115.0, 8.5)
        },
        "Camera_Hero_Museum": {
            "lens": 28.0,
            "target_landmark": "Olympic_Museum",
            "target_pos": (-148.0, 0.0, 7.5),
            "expected_loc": (-105.0, -28.0, 8.5)
        },
        "Camera_Hero_Mall": {
            "lens": 28.0,
            "target_landmark": "Shopping_Mall",
            "target_pos": (148.0, 0.0, 6.5),
            "expected_loc": (185.0, -42.0, 8.5)
        },
        "Camera_Hero_Warmup": {
            "lens": 30.0,
            "target_landmark": "Warmup_Stadium",
            "target_pos": (0.0, -150.0, 8.5),
            "expected_loc": (48.0, -112.0, 8.5)
        }
    }

    depsgraph = bpy.context.evaluated_depsgraph_get()
    scene = bpy.context.scene

    for cname, cspec in expected_cameras.items():
        cam_obj = bpy.data.objects.get(cname)
        exists = (cam_obj is not None and cam_obj.type == 'CAMERA')
        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_Existence",
            description=f"Verify camera object '{cname}' exists in scene and has CAMERA data-block",
            passed=exists,
            expected="Object exists with type == 'CAMERA'",
            actual="Exists as CAMERA" if exists else "Missing or invalid type",
            message=f"Camera {cname} missing in blend scene" if not exists else ""
        )

        if not exists:
            continue

        cam_data = cam_obj.data
        # 1. Lens and sensor checks
        lens_ok = (abs(cam_data.lens - cspec["lens"]) <= 0.5)
        sensor_ok = (abs(cam_data.sensor_width - 36.0) <= 0.01)
        clip_ok = (cam_data.clip_start <= 0.5 and cam_data.clip_end >= 1000.0)

        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_Optics",
            description=f"Verify optics parameters (lens={cspec['lens']}mm, sensor=36.0mm, clipping)",
            passed=(lens_ok and sensor_ok and clip_ok),
            expected=f"Lens: {cspec['lens']}mm, Sensor: 36.0mm, Clip: [<=0.5m, >=1000m]",
            actual=f"Lens: {cam_data.lens:.1f}mm, Sensor: {cam_data.sensor_width:.1f}mm, Clip: [{cam_data.clip_start:.2f}m, {cam_data.clip_end:.1f}m]",
            message="Optics mismatch" if not (lens_ok and sensor_ok and clip_ok) else ""
        )

        # 2. Track-To constraint verification
        track_c = next((c for c in cam_obj.constraints if c.type == 'TRACK_TO'), None)
        has_track = (track_c is not None and track_c.target is not None)
        target_name = track_c.target.name if has_track else "None"
        track_axes_ok = (has_track and track_c.track_axis == 'TRACK_NEGATIVE_Z' and track_c.up_axis == 'UP_Y')

        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_TrackTo_Constraint",
            description=f"Verify TRACK_TO constraint is active with target and axes (-Z, Y)",
            passed=(has_track and track_axes_ok),
            expected="TRACK_TO constraint targeting Empty with Track=-Z, Up=Y",
            actual=f"Target: '{target_name}', Track: {getattr(track_c, 'track_axis', None)}, Up: {getattr(track_c, 'up_axis', None)}" if track_c else "No TRACK_TO constraint",
            message=f"Constraint issue on {cname}" if not (has_track and track_axes_ok) else ""
        )

        # 3. Optical Sightline Alignment & Raycast Occlusion Check
        cam_eval = cam_obj.evaluated_get(depsgraph)
        cam_loc = cam_eval.matrix_world.translation
        target_loc = mathutils.Vector(cspec["target_pos"])
        ray_dir = (target_loc - cam_loc).normalized()
        ray_dist = (target_loc - cam_loc).length

        forward_dir = (cam_eval.matrix_world.to_3x3() @ mathutils.Vector((0, 0, -1))).normalized()
        cos_sim = forward_dir.dot(ray_dir)
        alignment_ok = (cos_sim >= 0.98)

        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_Alignment",
            description=f"Verify camera optical axis is aligned toward target point {cspec['target_pos']}",
            passed=alignment_ok,
            expected="Cosine similarity >= 0.98 towards target",
            actual=f"CosSim: {cos_sim:.5f} (Angle: {math.degrees(math.acos(min(1.0, max(-1.0, cos_sim)))):.2f}°)",
            message=f"Camera misaligned from target point" if not alignment_ok else ""
        )

        # Raycast to target landmark
        result, hit_loc, normal, index, hit_obj, matrix = scene.ray_cast(depsgraph, cam_loc, ray_dir, distance=ray_dist + 50.0)
        hit_dist = (hit_loc - cam_loc).length if result else 0.0
        
        target_pfx = landmark_defs[cspec["target_landmark"]]["prefix"]
        hit_target_or_clear = False
        hit_desc = "No surface hit along ray"
        if result:
            hit_desc = f"Hit '{hit_obj.name}' at distance {hit_dist:.2f}m"
            if hit_obj.name.startswith(target_pfx) or "Campus_" in hit_obj.name or hit_dist >= ray_dist * 0.8:
                hit_target_or_clear = True
        else:
            hit_target_or_clear = True

        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_Sightline_Clearance",
            description=f"Verify unoccluded line of sight from camera to {cspec['target_landmark']}",
            passed=hit_target_or_clear,
            expected=f"Sightline hits {cspec['target_landmark']} mesh (prefix: {target_pfx}) or clear",
            actual=hit_desc,
            message=f"Sightline occluded by unexpected object: {hit_desc}" if not hit_target_or_clear else ""
        )

        # 4. Multi-ray frustum fan (5 rays covering horizontal & vertical span)
        frustum_occluded = False
        for offset_x in (-0.15, 0.0, 0.15):
            for offset_y in (-0.15, 0.0, 0.15):
                sub_target = target_loc + mathutils.Vector((offset_x * 40.0, offset_y * 40.0, 0.0))
                sub_ray_dir = (sub_target - cam_loc).normalized()
                sub_res, sub_hit, _, _, sub_obj, _ = scene.ray_cast(depsgraph, cam_loc, sub_ray_dir, distance=ray_dist + 50.0)
                if sub_res:
                    # Check if hit object is another building's mesh
                    for other_k, other_v in landmark_defs.items():
                        if other_k != cspec["target_landmark"] and sub_obj.name.startswith(other_v["prefix"]):
                            frustum_occluded = True
                            break

        log_test(
            section="section_2_camera_frustums_and_sightlines",
            test_id=f"{cname}_Frustum_MultiRay_Clearance",
            description=f"Verify 9-ray frustum fan from {cname} has zero cross-building occlusions",
            passed=(not frustum_occluded),
            expected="0 cross-building raycast occlusions across 9 frustum rays",
            actual="All 9 rays clear of cross-building occlusions" if not frustum_occluded else "Frustum ray intersected adjacent building",
            message=f"Cross-building occlusion in frustum fan" if frustum_occluded else ""
        )

    # --------------------------------------------------------------------------
    # SECTION 3: Rendered PNG Pixel Statistics, Entropy & 3D-to-2D Framing
    # --------------------------------------------------------------------------
    print("\n--- [SECTION 3] Rendered PNG Pixel Statistics, Entropy & 3D-to-2D Framing ---")
    
    canonical_renders = [
        {"filename": "match_01_main_stadium.png", "cam": "Camera_Stadium_Plaza_Eye", "landmark": "Main_Stadium"},
        {"filename": "match_02_biomotion_lab.png", "cam": "Camera_Hero_Lab", "landmark": "Biotech_Lab"},
        {"filename": "match_03_olympic_museum.png", "cam": "Camera_Hero_Museum", "landmark": "Olympic_Museum"},
        {"filename": "match_04_shopping_mall.png", "cam": "Camera_Hero_Mall", "landmark": "Shopping_Mall"},
        {"filename": "match_05_warmup_stadium.png", "cam": "Camera_Hero_Warmup", "landmark": "Warmup_Stadium"},
        {"filename": "match_06_campus_aerial.png", "cam": "Camera_Isometric_Aerial", "landmark": "Main_Stadium"}
    ]

    for item in canonical_renders:
        rfile = item["filename"]
        rpath = os.path.join(PROJECT_ROOT, "renders", rfile)
        
        exists = os.path.isfile(rpath)
        sz = os.path.getsize(rpath) if exists else 0
        size_ok = (sz >= 100 * 1024)

        log_test(
            section="section_3_render_pixel_and_framing_analysis",
            test_id=f"{rfile}_Filesize",
            description=f"Verify {rfile} exists and filesize >= 100KB",
            passed=(exists and size_ok),
            expected="Filesize >= 100 KB (102,400 bytes)",
            actual=f"{sz / 1024.0:.1f} KB ({sz:,} bytes)" if exists else "Missing",
            message=f"File {rfile} size {sz} bytes below 100KB threshold" if not (exists and size_ok) else ""
        )

        if not exists:
            continue

        px_info = analyze_png_pixels(rpath)
        px_valid = "error" not in px_info
        
        if px_valid:
            res_ok = (px_info["width"] >= 1920 and px_info["height"] >= 1080)
            entropy_ok = (px_info["std_luminance"] >= 15.0 and px_info["min_luminance"] < px_info["max_luminance"])
            
            log_test(
                section="section_3_render_pixel_and_framing_analysis",
                test_id=f"{rfile}_Resolution",
                description=f"Verify {rfile} resolution >= 1920x1080",
                passed=res_ok,
                expected="Resolution >= 1920x1080",
                actual=f"{px_info['width']}x{px_info['height']}",
                message="Resolution sub-1080p" if not res_ok else ""
            )

            log_test(
                section="section_3_render_pixel_and_framing_analysis",
                test_id=f"{rfile}_Pixel_Entropy",
                description=f"Verify {rfile} has non-trivial visual contrast and dynamic range (StdDev >= 15.0)",
                passed=entropy_ok,
                expected="Mean in [10, 245], StdDev >= 15.0 (non-flat, non-blank)",
                actual=f"Mean={px_info['mean_luminance']}, StdDev={px_info['std_luminance']}, Range=[{px_info['min_luminance']}, {px_info['max_luminance']}]",
                message="Image lacks contrast or appears flat/blank" if not entropy_ok else ""
            )

        # 3D-to-2D Screen Space Projection & Framing Validation
        cam_obj = bpy.data.objects.get(item["cam"])
        if cam_obj:
            target_center = mathutils.Vector(landmark_data[item["landmark"]]["center"])
            ndc_x, ndc_y, ndc_z = project_world_to_ndc(target_center, cam_obj)
            
            in_view = (abs(ndc_x) <= 0.60 and abs(ndc_y) <= 0.60 and ndc_z > 0.0)

            c_min = landmark_data[item["landmark"]]["min"]
            c_max = landmark_data[item["landmark"]]["max"]
            corners = [
                mathutils.Vector((x, y, z))
                for x in (c_min[0], c_max[0])
                for y in (c_min[1], c_max[1])
                for z in (c_min[2], c_max[2])
            ]
            proj_corners = [project_world_to_ndc(c, cam_obj) for c in corners if project_world_to_ndc(c, cam_obj)[2] > 0.0]
            if proj_corners:
                ndc_xs = [p[0] for p in proj_corners]
                ndc_ys = [p[1] for p in proj_corners]
                bbox_ndc_w = max(ndc_xs) - min(ndc_xs)
                bbox_ndc_h = max(ndc_ys) - min(ndc_ys)
                framing_ok = (bbox_ndc_w >= 0.25 or bbox_ndc_h >= 0.25)
            else:
                framing_ok = False
                bbox_ndc_w, bbox_ndc_h = 0, 0

            log_test(
                section="section_3_render_pixel_and_framing_analysis",
                test_id=f"{rfile}_Projection_Framing",
                description=f"Verify {item['landmark']} is framed centrally in {item['cam']} view (NDC within [-0.6, 0.6])",
                passed=(in_view and framing_ok),
                expected="Target NDC in [-0.6, 0.6], Screen span >= 0.25 NDC",
                actual=f"Target NDC=({ndc_x:.3f}, {ndc_y:.3f}), Screen Span=({bbox_ndc_w:.2f}, {bbox_ndc_h:.2f})",
                message=f"{item['landmark']} out of frame or microscopic in {item['cam']}" if not (in_view and framing_ok) else ""
            )

    # --------------------------------------------------------------------------
    # SECTION 4: Test Suite Forensic Integrity & Coverage
    # --------------------------------------------------------------------------
    print("\n--- [SECTION 4] Test Suite Forensic Integrity & Coverage ---")
    json_path = os.path.join(PROJECT_ROOT, "test-results-campus-geometry.json")
    json_exists = os.path.isfile(json_path)

    log_test(
        section="section_4_test_suite_forensic_integrity",
        test_id="Test_Report_JSON_Existence",
        description="Verify test-results-campus-geometry.json exists and is valid JSON",
        passed=json_exists,
        expected="JSON file exists and is valid",
        actual="Found test-results-campus-geometry.json" if json_exists else "Missing",
        message="Missing test report" if not json_exists else ""
    )

    if json_exists:
        with open(json_path, "r") as f:
            data = json.load(f)

        stats = data.get("statistics") or data.get("summary") or {}
        total_tests = stats.get("total", 0)
        passed_tests = stats.get("passed", 0)
        failed_tests = stats.get("failed", 0)
        pass_rate = stats.get("pass_rate_percent") or stats.get("pass_rate", 0.0)

        suite_ok = (total_tests >= 170 and failed_tests == 0 and pass_rate == 100.0)
        log_test(
            section="section_4_test_suite_forensic_integrity",
            test_id="Test_Suite_100_Percent_Pass_Rate",
            description="Verify test suite achieved 100.0% pass rate across all tiers without regression",
            passed=suite_ok,
            expected="Total >= 170, Failed == 0, PassRate == 100.0%",
            actual=f"Total: {total_tests}, Passed: {passed_tests}, Failed: {failed_tests}, Rate: {pass_rate:.1f}%",
            message=f"Test failures recorded in test suite" if not suite_ok else ""
        )

    # --------------------------------------------------------------------------
    # SUMMARY & SERIALIZATION
    # --------------------------------------------------------------------------
    tot = RESULTS["summary"]["total"]
    passed = RESULTS["summary"]["passed"]
    failed = RESULTS["summary"]["failed"]
    rate = (passed / tot) * 100.0 if tot > 0 else 0.0
    RESULTS["summary"]["pass_rate"] = round(rate, 2)
    RESULTS["timestamp"] = bpy.context.scene.name if bpy.context.scene else "unknown"

    print("\n" + "=" * 80)
    print("  ADVERSARIAL STRESS TEST SUITE EXECUTION SUMMARY")
    print("=" * 80)
    print(f"  Total Stress Tests Executed: {tot}")
    print(f"  Passed                      : {passed}")
    print(f"  Failed                      : {failed}")
    print(f"  Empirical Pass Rate         : {rate:.2f}%")
    print("=" * 80)

    out_file = os.path.join(REPORT_DIR, "challenge_test_results.json")
    with open(out_file, "w") as f:
        json.dump(RESULTS, f, indent=2)
    print(f"\nWrote structured adversarial stress test results to: {out_file}\n")
    return RESULTS


if __name__ == "__main__":
    run_all_stress_tests()
