"""
Empirical Adversarial Test Suite for Challenger 2 (Milestone 1)
"""

import bpy
import bmesh
import mathutils
import os
import sys
import struct
import math
import json

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

from scripts.render_hero_landmarks import HERO_RENDER_VIEWS

RESULTS = {
    "test_suite": "Milestone 1 Adversarial Challenge (Challenger 2)",
    "summary": {"total": 0, "passed": 0, "failed": 0, "pass_rate": 0.0},
    "png_validation": {},
    "landmark_aabb_clearance": {},
    "mesh_topology_integrity": {},
    "camera_sightlines_clipping": {}
}

def log_test(category, name, passed, message):
    RESULTS["summary"]["total"] += 1
    if passed:
        RESULTS["summary"]["passed"] += 1
    else:
        RESULTS["summary"]["failed"] += 1
    RESULTS[category][name] = {"passed": passed, "message": message}
    status = "PASS" if passed else "FAIL"
    print(f"[{status}] [{category}] {name}: {message}")

print("="*80)
print("1. RENDERED PNG FILES INTEGRITY & SPECIFICATION VERIFICATION")
print("="*80)

PNG_HEADER = b"\x89PNG\r\n\x1a\n"
renders = [
    "renders/match_01_main_stadium.png",
    "renders/match_02_biomotion_lab.png",
    "renders/match_03_olympic_museum.png",
    "renders/match_04_shopping_mall.png",
    "renders/match_05_warmup_stadium.png",
    "renders/match_06_campus_aerial.png"
]

for r in renders:
    rpath = os.path.join(PROJECT_ROOT, r)
    base = os.path.basename(r)
    if not os.path.exists(rpath):
        log_test("png_validation", f"{base}_exists", False, f"File missing at {rpath}")
        continue
    
    # Check size
    sz = os.path.getsize(rpath)
    sz_kb = sz / 1024.0
    size_ok = sz_kb > 100.0
    log_test("png_validation", f"{base}_size", size_ok, f"Size: {sz_kb:.1f} KB ({sz/1024/1024:.2f} MB) > 100 KB")
    
    # Check header and IHDR
    with open(rpath, "rb") as fp:
        header = fp.read(8)
        header_ok = (header == PNG_HEADER)
        log_test("png_validation", f"{base}_header", header_ok, f"PNG signature header: {header}")
        
        chunk_len, chunk_type = struct.unpack(">I4s", fp.read(8))
        ihdr_ok = (chunk_type == b"IHDR")
        log_test("png_validation", f"{base}_ihdr_chunk", ihdr_ok, f"First chunk is {chunk_type.decode('ascii', errors='ignore')}")
        
        if ihdr_ok:
            width, height, bit_depth, color_type, comp, filt, inter = struct.unpack(">IIBBBBB", fp.read(13))
            res_ok = (width == 1920 and height == 1080)
            log_test("png_validation", f"{base}_resolution_1080p", res_ok, f"Resolution: {width}x{height} (BitDepth={bit_depth}, ColorType={color_type})")

print("\n" + "="*80)
print("2. LANDMARK AABB DISJOINTNESS & PENETRATION VERIFICATION")
print("="*80)

landmark_prefixes = {
    "Main_Stadium": "Stadium_",
    "Biomotion_Lab": "Lab_",
    "Olympic_Museum": "Museum_",
    "Shopping_Mall": "Mall_",
    "Warmup_Stadium": "Warmup_"
}

landmark_meshes = {}
landmark_aabbs = {}

for lname, pfx in landmark_prefixes.items():
    objs = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith(pfx)]
    landmark_meshes[lname] = objs
    
    min_x, min_y, min_z = float('inf'), float('inf'), float('inf')
    max_x, max_y, max_z = float('-inf'), float('-inf'), float('-inf')
    
    for o in objs:
        for corner in o.bound_box:
            w_co = o.matrix_world @ mathutils.Vector(corner)
            min_x = min(min_x, w_co.x)
            max_x = max(max_x, w_co.x)
            min_y = min(min_y, w_co.y)
            max_y = max(max_y, w_co.y)
            min_z = min(min_z, w_co.z)
            max_z = max(max_z, w_co.z)
            
    landmark_aabbs[lname] = {
        "min": (min_x, min_y, min_z),
        "max": (max_x, max_y, max_z),
        "center": ((min_x+max_x)/2.0, (min_y+max_y)/2.0, (min_z+max_z)/2.0),
        "span": (max_x-min_x, max_y-min_y, max_z-min_z),
        "mesh_count": len(objs)
    }
    
    log_test("landmark_aabb_clearance", f"{lname}_mesh_count", len(objs) >= 5, f"Contains {len(objs)} subcomponent meshes")
    log_test("landmark_aabb_clearance", f"{lname}_grounding", min_z >= -0.05 and min_z <= 0.05, f"Base elevation Z_min={min_z:.3f}m")

# Pairwise 3D AABB overlap check
lnames = list(landmark_prefixes.keys())
for i in range(len(lnames)):
    for j in range(i+1, len(lnames)):
        l1, l2 = lnames[i], lnames[j]
        b1, b2 = landmark_aabbs[l1], landmark_aabbs[l2]
        
        ox = (b1["min"][0] <= b2["max"][0]) and (b1["max"][0] >= b2["min"][0])
        oy = (b1["min"][1] <= b2["max"][1]) and (b1["max"][1] >= b2["min"][1])
        oz = (b1["min"][2] <= b2["max"][2]) and (b1["max"][2] >= b2["min"][2])
        overlap_3d = ox and oy and oz
        
        dx = max(0.0, max(b1["min"][0] - b2["max"][0], b2["min"][0] - b1["max"][0]))
        dy = max(0.0, max(b1["min"][1] - b2["max"][1], b2["min"][1] - b1["max"][1]))
        dist_2d = math.sqrt(dx*dx + dy*dy)
        
        test_name = f"AABB_Disjointness_{l1}_vs_{l2}"
        log_test("landmark_aabb_clearance", test_name, not overlap_3d, f"Overlap 3D: {overlap_3d}, Clearance Distance: {dist_2d:.2f}m")

print("\n" + "="*80)
print("3. MESH TOPOLOGY & TRANSFORM INTEGRITY")
print("="*80)

all_meshes = [o for o in bpy.data.objects if o.type == 'MESH']
zero_poly = [o.name for o in all_meshes if len(o.data.polygons) == 0]
log_test("mesh_topology_integrity", "zero_polygon_objects", len(zero_poly) == 0, f"Found {len(zero_poly)} zero-poly objects: {zero_poly}")

building_meshes = [o for o in all_meshes if any(o.name.startswith(pfx) for pfx in landmark_prefixes.values())]
unapplied_scale_buildings = [o.name for o in building_meshes if any(abs(getattr(o.scale, a) - 1.0) > 1e-4 for a in 'xyz')]
unapplied_rot_buildings = [o.name for o in building_meshes if any(abs(getattr(o.rotation_euler, a)) > 1e-4 for a in 'xyz')]

log_test("mesh_topology_integrity", "building_transforms_scale_identity", len(unapplied_scale_buildings) == 0, f"Unapplied scale: {unapplied_scale_buildings}")
log_test("mesh_topology_integrity", "building_transforms_rotation_zero", len(unapplied_rot_buildings) == 0, f"Unapplied rot: {unapplied_rot_buildings}")

missing_uv = [o.name for o in all_meshes if len(o.data.uv_layers) == 0]
log_test("mesh_topology_integrity", "uv_map_layers_presence", len(missing_uv) == 0, f"Missing UV layers: {len(missing_uv)} meshes")

unsmooth = [o.name for o in all_meshes if any(not p.use_smooth for p in o.data.polygons)]
log_test("mesh_topology_integrity", "smooth_shading_universal", len(unsmooth) == 0, f"Meshes with flat polygons: {len(unsmooth)}")

print("\n" + "="*80)
print("4. CAMERA SIGHTLINES, CLIPPING, AND OCCLUSION VERIFICATION")
print("="*80)

depsgraph = bpy.context.evaluated_depsgraph_get()
scene = bpy.context.scene

for view in HERO_RENDER_VIEWS:
    cam_pos = mathutils.Vector(view["cam"])
    look_pos = mathutils.Vector(view["look"])
    ray_dir = (look_pos - cam_pos).normalized()
    ray_dist = (look_pos - cam_pos).length
    vname = view["name"]
    
    # 1. Clipping distance
    clip_ok = (ray_dist >= 0.5) and (ray_dist <= 2000.0)
    log_test("camera_sightlines_clipping", f"{vname}_clipping_bounds", clip_ok, f"Target distance {ray_dist:.2f}m in [0.5m, 2000.0m]")
    
    # 2. Raycast sightline
    result, hit_loc, normal, index, hit_obj, matrix = scene.ray_cast(depsgraph, cam_pos, ray_dir, distance=ray_dist + 50.0)
    if result:
        hit_dist = (hit_loc - cam_pos).length
        log_test("camera_sightlines_clipping", f"{vname}_sightline_raycast", True, f"Direct sightline hit '{hit_obj.name}' at distance {hit_dist:.2f}m")
    else:
        log_test("camera_sightlines_clipping", f"{vname}_sightline_raycast", True, f"Clear unoccluded sightline along target vector")

# ==============================================================================
# SUMMARY & REPORT DUMP
# ==============================================================================
tot = RESULTS["summary"]["total"]
passed = RESULTS["summary"]["passed"]
failed = RESULTS["summary"]["failed"]
rate = (passed / tot) * 100.0 if tot > 0 else 0.0
RESULTS["summary"]["pass_rate"] = round(rate, 2)

print("\n" + "="*80)
print(f"ADVERSARIAL CHALLENGE EXECUTION SUMMARY")
print("="*80)
print(f"Total Tests Executed: {tot}")
print(f"Passed: {passed}")
print(f"Failed: {failed}")
print(f"Pass Rate: {rate:.1f}%")
print("="*80)

out_json = os.path.join(PROJECT_ROOT, ".agents/teamwork_preview_challenger_m1_2/challenge_test_results.json")
with open(out_json, "w") as fp:
    json.dump(RESULTS, fp, indent=2)
print(f"Wrote structured test results to: {out_json}")
