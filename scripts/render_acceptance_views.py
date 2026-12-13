#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Acceptance Views Renderer (Cycles CPU 1080p)
# ==============================================================================
# Renders 4 high-resolution (1920x1080) visual acceptance PNG views using Cycles CPU:
# 1. renders/acceptance_isometric_aerial.png (Camera_Isometric_Aerial)
# 2. renders/acceptance_stadium_plaza.png (Camera_Stadium_Plaza_Eye)
# 3. renders/acceptance_north_south_axis.png (Camera_Axial_North_South)
# 4. renders/acceptance_east_west_axis.png (Camera_Axial_East_West)
# ==============================================================================

import os
import sys
import time
import math
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))


def render_all_acceptance_views(blend_path=None, samples=32):
    """Renders the 4 acceptance camera views in Cycles CPU at 1080p resolution."""
    blend_file = blend_path or os.path.join(PROJECT_ROOT, "campus_master_scene.blend")
    if not os.path.exists(blend_file):
        raise FileNotFoundError(f"Master scene file not found at: {blend_file}")

    print(f"Loading master scene from: {blend_file}")
    bpy.ops.wm.open_mainfile(filepath=blend_file)

    renders_dir = os.path.join(PROJECT_ROOT, "renders")
    os.makedirs(renders_dir, exist_ok=True)

    scene = bpy.context.scene

    # Configure Cycles Engine for fast, clean CPU rendering
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = samples
    scene.cycles.preview_samples = 8
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 4

    # 1080p Resolution
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'
    scene.render.image_settings.color_depth = '8'
    scene.render.image_settings.compression = 15

    views = [
        {
            "camera_name": "Camera_Isometric_Aerial",
            "output_filename": "acceptance_isometric_aerial.png",
            "title": "Isometric High-Angle Campus Overview (45° Diagonal)"
        },
        {
            "camera_name": "Camera_Stadium_Plaza_Eye",
            "output_filename": "acceptance_stadium_plaza.png",
            "title": "Main Stadium Eye-Level Concourse & Plaza"
        },
        {
            "camera_name": "Camera_Axial_North_South",
            "output_filename": "acceptance_north_south_axis.png",
            "title": "Longitudinal Axial View (North Lab -> Stadium -> South Warm-up Arena)"
        },
        {
            "camera_name": "Camera_Axial_East_West",
            "output_filename": "acceptance_east_west_axis.png",
            "title": "Transverse Axial View (West Museum -> Stadium -> East Shopping Mall)"
        },
        {
            "camera_name": "Camera_Hero_MainStadium",
            "output_filename": "concept_hero_main_stadium.png",
            "title": "Hero Main Stadium Perspective matching concept_main_stadium.png"
        },
        {
            "camera_name": "Camera_Hero_WarmupStadium",
            "output_filename": "concept_hero_warmup_stadium.png",
            "title": "Hero Warm-up Stadium Perspective matching concept_warmup_stadium.png"
        },
        {
            "camera_name": "Camera_Hero_Lab",
            "output_filename": "concept_hero_biotech_lab.png",
            "title": "Hero Biomechanics Lab Perspective matching concept_futuristic_lab.png"
        },
        {
            "camera_name": "Camera_Hero_Mall",
            "output_filename": "concept_hero_shopping_mall.png",
            "title": "Hero Shopping Mall Perspective matching concept_shopping_mall.png"
        },
        {
            "camera_name": "Camera_Hero_Museum",
            "output_filename": "concept_hero_museum.png",
            "title": "Hero Olympic Museum Perspective matching concept_museum.png"
        }
    ]

    print("\n=======================================================")
    print(f"  RENDERING {len(views)} ACCEPTANCE & HERO VIEWS (Cycles CPU 1080p) ")
    print("=======================================================")

    results = []
    total_start_time = time.time()

    for idx, view_info in enumerate(views, start=1):
        cam_name = view_info["camera_name"]
        out_filename = view_info["output_filename"]
        title = view_info["title"]
        out_path = os.path.join(renders_dir, out_filename)

        cam_obj = bpy.data.objects.get(cam_name)
        if not cam_obj:
            print(f"[{idx}/4] ERROR: Camera '{cam_name}' not found in scene!")
            results.append({"name": out_filename, "status": "FAIL", "error": "Camera not found"})
            continue

        scene.camera = cam_obj
        scene.render.filepath = out_path

        print(f"\n[{idx}/4] Rendering: {title}")
        print(f"      Camera: {cam_name} | Target: {out_path}")
        print(f"      Resolution: 1920x1080 | Samples: {samples}")

        start_t = time.time()
        bpy.ops.render.render(write_still=True)
        elapsed = time.time() - start_t

        if os.path.exists(out_path):
            fsize = os.path.getsize(out_path)
            print(f"      ✓ Rendered successfully in {elapsed:.2f}s ({fsize:,d} bytes)")
            results.append({
                "name": out_filename,
                "title": title,
                "camera": cam_name,
                "path": out_path,
                "size_bytes": fsize,
                "elapsed_seconds": round(elapsed, 2),
                "status": "PASS"
            })
        else:
            print(f"      ✗ Failed to write render file: {out_path}")
            results.append({"name": out_filename, "status": "FAIL", "error": "Output file not written"})

    total_elapsed = time.time() - total_start_time
    print("\n=======================================================")
    print(f"  RENDERING SUMMARY ({total_elapsed:.1f}s Total Elapsed) ")
    print("=======================================================")
    for r in results:
        status_symbol = "✓" if r.get("status") == "PASS" else "✗"
        if r.get("status") == "PASS":
            print(f"  {status_symbol} {r['name']:<35} | {r['size_bytes']:>10,d} B | {r['elapsed_seconds']:>6.1f}s | {r['title']}")
        else:
            print(f"  {status_symbol} {r['name']:<35} | FAILED: {r.get('error')}")

    return results


if __name__ == "__main__":
    render_all_acceptance_views(samples=12)

