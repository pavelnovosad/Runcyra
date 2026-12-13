#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Hero Landmark Cycles Rendering Suite (1080p)
# ==============================================================================
# Renders high-fidelity architectural hero perspectives for all 5 campus
# landmarks and whole campus aerial overview to match reference concept art:
#
# 1. match_01_main_stadium.png    - Main Olympic Stadium Plaza Perspective
# 2. match_02_biomotion_lab.png   - Biomotion Research Lab Hero Perspective
# 3. match_03_olympic_museum.png  - Olympic Heritage Museum Reflecting Pool
# 4. match_04_shopping_mall.png   - Adidas Innovation Hub Hero Perspective
# 5. match_05_warmup_stadium.png  - Warmup Training Stadium Visor Canopy
# 6. match_06_campus_aerial.png   - Campus Whole Aerial Overview Panorama
# ==============================================================================

import os
import sys
import math
import shutil
import bpy
import mathutils

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))
RENDER_DIR = os.path.join(PROJECT_ROOT, "renders")

HERO_RENDER_VIEWS = [
    {
        "id": 1,
        "name": "main_stadium",
        "canonical_out": "match_01_main_stadium.png",
        "aliases": ["render_01_main_stadium.png", "concept_hero_main_stadium.png"],
        "cam": (125.0, -125.0, 48.0),
        "look": (0.0, 0.0, 16.0),
        "lens": 30.0,
        "title": "Main Olympic Stadium Hero View"
    },
    {
        "id": 2,
        "name": "biomotion_lab",
        "canonical_out": "match_02_biomotion_lab.png",
        "aliases": ["match_03_futuristic_lab.png", "render_03_futuristic_lab.png", "concept_hero_biotech_lab.png"],
        "cam": (52.0, 115.0, 8.5),
        "look": (0.0, 150.0, 8.5),
        "lens": 28.0,
        "title": "Biomotion Research Lab Hero View"
    },
    {
        "id": 3,
        "name": "olympic_museum",
        "canonical_out": "match_03_olympic_museum.png",
        "aliases": ["match_05_museum.png", "render_05_museum.png", "concept_hero_museum.png"],
        "cam": (-105.0, -28.0, 8.5),
        "look": (-148.0, 0.0, 7.5),
        "lens": 26.0,
        "title": "Olympic Heritage Museum Hero View"
    },
    {
        "id": 4,
        "name": "shopping_mall",
        "canonical_out": "match_04_shopping_mall.png",
        "aliases": ["render_04_shopping_mall.png", "concept_hero_shopping_mall.png"],
        "cam": (185.0, -42.0, 8.5),
        "look": (148.0, 0.0, 6.5),
        "lens": 28.0,
        "title": "Adidas Innovation Hub Hero View"
    },
    {
        "id": 5,
        "name": "warmup_stadium",
        "canonical_out": "match_05_warmup_stadium.png",
        "aliases": ["match_02_warmup_stadium.png", "render_02_warmup_stadium.png", "concept_hero_warmup_stadium.png"],
        "cam": (48.0, -112.0, 8.5),
        "look": (0.0, -150.0, 8.5),
        "lens": 30.0,
        "title": "Warmup Training Stadium Hero View"
    },
    {
        "id": 6,
        "name": "campus_aerial",
        "canonical_out": "match_06_campus_aerial.png",
        "aliases": ["render_06_campus_aerial_panorama.png", "acceptance_isometric_aerial.png"],
        "cam": (280.0, -280.0, 220.0),
        "look": (0.0, 0.0, 15.0),
        "lens": 50.0,
        "title": "Campus Whole Aerial Panorama"
    }
]


def aim_camera(cam_obj, cam_pos, target_pos, lens=32.0):
    cp = mathutils.Vector(cam_pos)
    tp = mathutils.Vector(target_pos)
    cam_obj.location = cp
    dir_vec = tp - cp
    cam_obj.rotation_euler = dir_vec.to_track_quat('-Z', 'Y').to_euler()
    cam_obj.data.lens = lens
    cam_obj.data.clip_start = 0.5
    cam_obj.data.clip_end = 2000.0


def configure_render(scene, samples=32):
    scene.render.engine = "CYCLES"
    scene.render.resolution_x = 1920
    scene.render.resolution_y = 1080
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.cycles.samples = samples
    scene.cycles.device = 'CPU'
    try:
        scene.cycles.use_denoising = False
    except Exception:
        pass
    try:
        scene.cycles.max_bounces = 4
        scene.cycles.transparent_max_bounces = 4
        scene.cycles.transmission_bounces = 4
    except Exception:
        pass
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.exposure = 0.0


def render_all_hero_landmarks(samples=32):
    os.makedirs(RENDER_DIR, exist_ok=True)
    print("=" * 80)
    print("  3D ATHLETICS CAMPUS — HERO LANDMARK RENDERING SUITE (1080p)")
    print("=" * 80)

    blend_master = os.path.join(PROJECT_ROOT, "campus_master_scene.blend")
    if not os.path.isfile(blend_master):
        raise FileNotFoundError(f"Master scene file not found: {blend_master}")

    # Open master scene
    bpy.ops.wm.open_mainfile(filepath=blend_master)
    scene = bpy.context.scene
    configure_render(scene, samples=samples)

    # Setup render camera
    cam_obj = bpy.data.objects.get("Render_Hero_Cam")
    if not cam_obj:
        cam_data = bpy.data.cameras.new("Render_Hero_Cam_Data")
        cam_obj = bpy.data.objects.new("Render_Hero_Cam", cam_data)
        scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    results = []
    for spec in HERO_RENDER_VIEWS:
        print(f"\n--- [{spec['id']}/6] Rendering {spec['title']} ---")
        canonical_file = os.path.join(RENDER_DIR, spec["canonical_out"])

        aim_camera(cam_obj, spec["cam"], spec["look"], spec["lens"])
        scene.render.filepath = canonical_file
        bpy.ops.render.render(write_still=True)

        fsize = os.path.getsize(canonical_file) if os.path.isfile(canonical_file) else 0
        print(f"  ✓ Saved canonical render: {spec['canonical_out']} ({fsize:,d} bytes)")

        for alias in spec.get("aliases", []):
            alias_path = os.path.join(RENDER_DIR, alias)
            shutil.copyfile(canonical_file, alias_path)

        results.append({"spec": spec, "file": canonical_file, "size": fsize})

    print("\n" + "=" * 80)
    print("  HERO RENDERING SUITE EXECUTION SUMMARY")
    print("=" * 80)
    for r in results:
        sp = r["spec"]
        print(f"  ✓ {sp['canonical_out']:<32} | {r['size']:>10,d} B | {sp['title']}")
    print("=" * 80)
    return results


def main():
    render_all_hero_landmarks(samples=32)


if __name__ == "__main__":
    main()
