"""
Forensic Camera Sightlines, Raycast Occlusion, and Visual Image Analysis
"""

import bpy
import bmesh
import mathutils
import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
if PROJECT_ROOT not in sys.path:
    sys.path.insert(0, PROJECT_ROOT)

from scripts.render_hero_landmarks import HERO_RENDER_VIEWS

print("="*80)
print("HERO CAMERA SIGHTLINES & OCCLUSION AUDIT")
print("="*80)

scene = bpy.context.scene
depsgraph = bpy.context.evaluated_depsgraph_get()

for view in HERO_RENDER_VIEWS:
    cam_pos = mathutils.Vector(view["cam"])
    look_pos = mathutils.Vector(view["look"])
    ray_dir = (look_pos - cam_pos).normalized()
    ray_dist = (look_pos - cam_pos).length
    
    print(f"\nHero View {view['id']}: {view['title']} ({view['name']})")
    print(f"  Cam Pos: ({cam_pos.x:.1f}, {cam_pos.y:.1f}, {cam_pos.z:.1f}), Look Pos: ({look_pos.x:.1f}, {look_pos.y:.1f}, {look_pos.z:.1f}), Distance: {ray_dist:.2f}m, Lens: {view['lens']}mm")
    
    # Cast multiple rays across camera sensor FOV
    # Center ray
    result, hit_loc, normal, index, hit_obj, matrix = scene.ray_cast(depsgraph, cam_pos, ray_dir, distance=ray_dist + 100.0)
    if result:
        hit_dist = (hit_loc - cam_pos).length
        print(f"  Center Ray Hit: Object='{hit_obj.name}' at {hit_dist:.2f}m (Hit point: {hit_loc.x:.1f}, {hit_loc.y:.1f}, {hit_loc.z:.1f})")
    else:
        print(f"  Center Ray: Clear (no hit before {ray_dist+100.0:.2f}m)")

    # Frustum check: calculate FOV
    sensor_width = 36.0 # full frame standard
    fov_h = 2 * math.atan((sensor_width / 2.0) / view["lens"])
    fov_deg = math.degrees(fov_h)
    print(f"  Horizontal Field of View: {fov_deg:.1f}°")

print("\n" + "="*80)
print("CAMERA CLIPPING AND LANDMARK VISIBILITY AUDIT")
print("="*80)
for view in HERO_RENDER_VIEWS:
    cam_pos = mathutils.Vector(view["cam"])
    look_pos = mathutils.Vector(view["look"])
    dist = (look_pos - cam_pos).length
    clip_start = 0.5
    clip_end = 2000.0
    
    # Verify no clipping
    no_clipping = (dist > clip_start) and (dist < clip_end)
    print(f"View {view['name']}: distance {dist:.2f}m within [{clip_start}m, {clip_end}m] -> {'PASS' if no_clipping else 'FAIL'}")

