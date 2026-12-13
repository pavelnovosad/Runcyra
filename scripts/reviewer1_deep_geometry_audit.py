#!/usr/bin/env python3
"""
Independent Deep Forensic Geometry & Architectural Audit Script for Reviewer 1
Executed in Blender against campus_master_scene.blend
"""

import bpy
import bmesh
import mathutils
import math
import json
import os

def run_audit():
    report = {}
    
    # 1. General Scene Stats
    total_objects = len(bpy.data.objects)
    mesh_objects = [o for o in bpy.data.objects if o.type == 'MESH']
    camera_objects = [o for o in bpy.data.objects if o.type == 'CAMERA']
    light_objects = [o for o in bpy.data.objects if o.type == 'LIGHT']
    empty_objects = [o for o in bpy.data.objects if o.type == 'EMPTY']
    
    total_verts = sum(len(o.data.vertices) for o in mesh_objects)
    total_polys = sum(len(o.data.polygons) for o in mesh_objects)
    
    # Check 0-polygon meshes
    zero_poly_meshes = [o.name for o in mesh_objects if len(o.data.polygons) == 0]
    
    # Check smooth shading
    non_smooth_poly_objects = []
    for o in mesh_objects:
        non_smooth_count = sum(1 for p in o.data.polygons if not p.use_smooth)
        if non_smooth_count > 0:
            non_smooth_poly_objects.append((o.name, non_smooth_count, len(o.data.polygons)))
            
    # Check UV layers
    missing_uv_objects = [o.name for o in mesh_objects if not o.data.uv_layers]
    
    # Check materials
    missing_mat_objects = [o.name for o in mesh_objects if not o.data.materials or not any(m for m in o.data.materials)]
    
    # Check Transforms
    unapplied_scale_objects = [o.name for o in mesh_objects if any(abs(s - 1.0) > 1e-3 for s in o.scale)]
    
    report["general_scene"] = {
        "total_objects": total_objects,
        "mesh_objects_count": len(mesh_objects),
        "camera_objects_count": len(camera_objects),
        "light_objects_count": len(light_objects),
        "empty_objects_count": len(empty_objects),
        "total_verts": total_verts,
        "total_polys": total_polys,
        "zero_poly_meshes": zero_poly_meshes,
        "non_smooth_poly_objects": non_smooth_poly_objects,
        "missing_uv_objects": missing_uv_objects,
        "missing_mat_objects": missing_mat_objects,
        "unapplied_scale_objects": unapplied_scale_objects
    }
    
    # 2. Collections inspection
    collections_info = {}
    for col in bpy.data.collections:
        collections_info[col.name] = [o.name for o in col.objects]
    report["collections"] = collections_info
    
    # 3. Main Stadium Detailed Audit
    stadium_objs = [o for o in mesh_objects if "Stadium" in o.name]
    stadium_audit = {}
    for o in stadium_objs:
        bbox = [list(v) for v in o.bound_box]
        min_z = min(v[2] for v in o.bound_box)
        max_z = max(v[2] for v in o.bound_box)
        min_x = min(v[0] for v in o.bound_box)
        max_x = max(v[0] for v in o.bound_box)
        min_y = min(v[1] for v in o.bound_box)
        max_y = max(v[1] for v in o.bound_box)
        stadium_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "bounds_z": [min_z, max_z],
            "bounds_x": [min_x, max_x],
            "bounds_y": [min_y, max_y],
            "modifiers": [(m.name, m.type) for m in o.modifiers]
        }
    report["main_stadium"] = stadium_audit

    # 4. Biomotion Lab Detailed Audit
    lab_objs = [o for o in mesh_objects if "Lab" in o.name or "Biotech" in o.name or "Biomotion" in o.name]
    lab_audit = {}
    for o in lab_objs:
        lab_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "location": list(o.location),
            "modifiers": [(m.name, m.type) for m in o.modifiers]
        }
    report["biomotion_lab"] = lab_audit

    # 5. Olympic Museum Detailed Audit
    museum_objs = [o for o in mesh_objects if "Museum" in o.name or "Colonnade" in o.name]
    museum_audit = {}
    for o in museum_objs:
        museum_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "location": list(o.location),
            "modifiers": [(m.name, m.type) for m in o.modifiers]
        }
    report["olympic_museum"] = museum_audit

    # 6. Adidas Innovation Hub / Shopping Mall Detailed Audit
    mall_objs = [o for o in mesh_objects if "Mall" in o.name or "Shopping" in o.name or "Innovation" in o.name or "Hub" in o.name or "Retail" in o.name]
    mall_audit = {}
    for o in mall_objs:
        mall_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "location": list(o.location),
            "modifiers": [(m.name, m.type) for m in o.modifiers]
        }
    report["shopping_mall"] = mall_audit

    # 7. Warmup Stadium Detailed Audit
    warmup_objs = [o for o in mesh_objects if "Warmup" in o.name]
    warmup_audit = {}
    for o in warmup_objs:
        warmup_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "location": list(o.location),
            "modifiers": [(m.name, m.type) for m in o.modifiers]
        }
    report["warmup_stadium"] = warmup_audit

    # 8. Environment, Landscape & Terrain Detailed Audit
    env_objs = [o for o in mesh_objects if "Park" in o.name or "Terrain" in o.name or "Tree" in o.name or "Water" in o.name or "Plaza" in o.name or "Bollard" in o.name or "Bench" in o.name or "Hedge" in o.name]
    env_audit = {}
    for o in env_objs:
        env_audit[o.name] = {
            "verts": len(o.data.vertices),
            "polys": len(o.data.polygons),
            "materials": [m.name for m in o.data.materials if m],
            "dim": list(o.dimensions),
            "location": list(o.location)
        }
    report["environment"] = env_audit

    # 9. Camera Rigs Detailed Audit
    cam_audit = {}
    for o in camera_objects:
        cam_data = o.data
        constraints = [(c.name, c.type, getattr(c.target, 'name', None) if hasattr(c, 'target') and c.target else None) for c in o.constraints]
        cam_audit[o.name] = {
            "location": list(o.location),
            "rotation_euler": [math.degrees(r) for r in o.rotation_euler],
            "lens": cam_data.lens,
            "sensor_width": cam_data.sensor_width,
            "sensor_height": cam_data.sensor_height,
            "clip_start": cam_data.clip_start,
            "clip_end": cam_data.clip_end,
            "constraints": constraints
        }
    report["cameras"] = cam_audit

    # 10. Deep Architectural Feature Validation
    arch_checks = {}
    
    # 10.1 Glulam arches & titanium caps
    arches_obj = bpy.data.objects.get("Stadium_Timber_Arches")
    titanium_obj = bpy.data.objects.get("Stadium_Arch_Titanium_Caps")
    arch_checks["stadium_glulam_arches_present"] = arches_obj is not None and len(arches_obj.data.polygons) > 100
    arch_checks["stadium_titanium_caps_present"] = titanium_obj is not None and len(titanium_obj.data.polygons) > 50
    if arches_obj:
        arch_checks["arches_polys"] = len(arches_obj.data.polygons)
        arch_checks["arches_dim"] = list(arches_obj.dimensions)
    if titanium_obj:
        arch_checks["titanium_caps_polys"] = len(titanium_obj.data.polygons)

    # 10.2 ETFE canopy & cushions
    etfe_obj = bpy.data.objects.get("Stadium_ETFE_Canopy")
    arch_checks["etfe_canopy_present"] = etfe_obj is not None and len(etfe_obj.data.polygons) > 100
    if etfe_obj:
        arch_checks["etfe_polys"] = len(etfe_obj.data.polygons)
        arch_checks["etfe_dim"] = list(etfe_obj.dimensions)

    # 10.3 Stadium seating bowl & tartan track
    seating_obj = bpy.data.objects.get("Stadium_Seating_Bowl")
    track_obj = bpy.data.objects.get("Stadium_Track")
    lanes_obj = bpy.data.objects.get("Stadium_Lanes")
    arch_checks["seating_bowl_present"] = seating_obj is not None and len(seating_obj.data.polygons) > 50
    arch_checks["track_present"] = track_obj is not None and len(track_obj.data.polygons) > 10
    arch_checks["lanes_present"] = lanes_obj is not None and len(lanes_obj.data.polygons) > 0
    if seating_obj:
        arch_checks["seating_polys"] = len(seating_obj.data.polygons)
        arch_checks["seating_dim"] = list(seating_obj.dimensions)
    if lanes_obj:
        arch_checks["lanes_polys"] = len(lanes_obj.data.polygons)

    # 10.4 Biomotion Lab monocoque, geodesic dome, skybridge, interior equipment
    lab_shell = bpy.data.objects.get("Lab_Body_Shell")
    lab_dome = bpy.data.objects.get("Lab_Geodesic_Dome")
    lab_dome_frame = bpy.data.objects.get("Lab_Dome_Frame")
    lab_bridge = bpy.data.objects.get("Lab_Skybridge_Glass")
    lab_truss = bpy.data.objects.get("Lab_Skybridge_Trusses")
    arch_checks["lab_shell_present"] = lab_shell is not None and len(lab_shell.data.polygons) > 50
    arch_checks["lab_dome_present"] = lab_dome is not None and len(lab_dome.data.polygons) > 50
    arch_checks["lab_dome_frame_present"] = lab_dome_frame is not None and len(lab_dome_frame.data.polygons) > 50
    arch_checks["lab_skybridge_present"] = lab_bridge is not None and len(lab_bridge.data.polygons) > 10
    arch_checks["lab_truss_present"] = lab_truss is not None and len(lab_truss.data.polygons) > 10
    if lab_shell:
        arch_checks["lab_shell_polys"] = len(lab_shell.data.polygons)
        arch_checks["lab_shell_dim"] = list(lab_shell.dimensions)

    # 10.5 Olympic Museum colonnade, dome, rings, chevron panels, stairs, pool
    mus_colonnade = bpy.data.objects.get("Museum_Colonnade")
    mus_dome = bpy.data.objects.get("Museum_Golden_Dome")
    mus_rings = bpy.data.objects.get("Museum_Olympic_Rings")
    mus_stairs = bpy.data.objects.get("Museum_Grand_Stairs")
    mus_pool = bpy.data.objects.get("Museum_Reflecting_Pool")
    arch_checks["museum_colonnade_present"] = mus_colonnade is not None and len(mus_colonnade.data.polygons) > 50
    arch_checks["museum_dome_present"] = mus_dome is not None and len(mus_dome.data.polygons) > 50
    arch_checks["museum_rings_present"] = mus_rings is not None and len(mus_rings.data.polygons) > 50
    arch_checks["museum_stairs_present"] = mus_stairs is not None and len(mus_stairs.data.polygons) > 20
    arch_checks["museum_pool_present"] = mus_pool is not None and len(mus_pool.data.polygons) > 0
    if mus_colonnade:
        arch_checks["museum_colonnade_polys"] = len(mus_colonnade.data.polygons)
        arch_checks["museum_colonnade_dim"] = list(mus_colonnade.dimensions)

    # 10.6 Adidas Innovation Hub / Shopping Mall ribbon terraces, cantilever canopy, interior
    mall_slabs = bpy.data.objects.get("Mall_Floor_Slabs")
    mall_canopy = bpy.data.objects.get("Mall_Ribbon_Fins") or bpy.data.objects.get("Mall_Facade_Glass")
    mall_sign = bpy.data.objects.get("Mall_Adidas_Signage")
    arch_checks["mall_slabs_present"] = mall_slabs is not None and len(mall_slabs.data.polygons) > 50
    arch_checks["mall_sign_present"] = mall_sign is not None and len(mall_sign.data.polygons) > 10

    # 10.7 Warmup Stadium C-wing canopy, track, telemetry totems
    warm_canopy = bpy.data.objects.get("Warmup_Canopy")
    warm_track = bpy.data.objects.get("Warmup_Track")
    warm_lanes = bpy.data.objects.get("Warmup_Lanes")
    warm_pylons = bpy.data.objects.get("Warmup_Timing_Pylons")
    arch_checks["warmup_canopy_present"] = warm_canopy is not None and len(warm_canopy.data.polygons) > 50
    arch_checks["warmup_track_present"] = warm_track is not None and len(warm_track.data.polygons) > 10
    arch_checks["warmup_lanes_present"] = warm_lanes is not None and len(warm_lanes.data.polygons) > 0
    arch_checks["warmup_pylons_present"] = warm_pylons is not None and len(warm_pylons.data.polygons) > 10
    if warm_canopy:
        arch_checks["warmup_canopy_polys"] = len(warm_canopy.data.polygons)
        arch_checks["warmup_canopy_dim"] = list(warm_canopy.dimensions)

    report["architectural_feature_checks"] = arch_checks

    with open("/Users/pavelnovosad/Desktop/Test/.agents/teamwork_preview_reviewer_m1_r2_1/audit_inspection_results.json", "w") as f:
        json.dump(report, f, indent=2)
    print("Audit JSON successfully written.")

if __name__ == "__main__":
    run_audit()
