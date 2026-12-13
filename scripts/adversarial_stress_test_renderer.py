#!/usr/bin/env python3
"""
Adversarial Stress Test Suite for Blender Rendering Pipeline & Image Probing
Challenger 2 Empirical Verification
"""

import os
import sys
import math
import shutil
import tempfile
import traceback

import bpy
import bmesh
import mathutils
import numpy as np

PROJECT_ROOT = "/Users/pavelnovosad/Desktop/Test"
sys.path.append(os.path.join(PROJECT_ROOT, "scripts"))

from render_hero_landmarks import (
    HERO_RENDER_VIEWS,
    setup_world_and_sun,
    configure_cycles,
    aim_camera,
    probe_png,
    _hdri_path
)


def test_adversarial_hdri_fallbacks():
    print("\n--- TEST SUITE 1: HDRI & Environment Fallback Stress Testing ---")
    results = []
    
    for tod in ["day", "dusk"]:
        # Test Normal HDRI path
        bpy.ops.wm.read_factory_settings(use_empty=True)
        gobj = setup_world_and_sun(tod=tod)
        world = bpy.context.scene.world
        has_nodes = world.use_nodes
        nodes_count = len(world.node_tree.nodes)
        sun = bpy.data.objects.get("HeroSun")
        res1 = {
            "case": f"Normal HDRI ({tod})",
            "world_has_nodes": has_nodes,
            "nodes_count": nodes_count,
            "has_sun": sun is not None,
            "sun_energy": sun.data.energy if sun else 0,
            "status": "PASS" if (has_nodes and sun is not None) else "FAIL"
        }
        results.append(res1)
        print(f"  [{res1['status']}] {res1['case']}: Nodes={nodes_count}, SunEnergy={res1['sun_energy']}")
        
        # Test Missing HDRI procedural fallback
        bpy.ops.wm.read_factory_settings(use_empty=True)
        # Temporarily mock _hdri_path to return None
        orig_hdri = os.path.join(PROJECT_ROOT, "hdri")
        import render_hero_landmarks
        old_fn = render_hero_landmarks._hdri_path
        render_hero_landmarks._hdri_path = lambda tod: None
        try:
            gobj_proc = setup_world_and_sun(tod=tod)
            world = bpy.context.scene.world
            res2 = {
                "case": f"Fallback Procedural Gradient Sky ({tod})",
                "world_has_nodes": world.use_nodes,
                "nodes_count": len(world.node_tree.nodes),
                "has_val_to_rgb": any(n.type == "VALTORGB" for n in world.node_tree.nodes),
                "status": "PASS" if any(n.type == "VALTORGB" for n in world.node_tree.nodes) else "FAIL"
            }
            results.append(res2)
            print(f"  [{res2['status']}] {res2['case']}: ColorRamp found={res2['has_val_to_rgb']}")
        finally:
            render_hero_landmarks._hdri_path = old_fn
            
    return results


def test_adversarial_camera_aiming():
    print("\n--- TEST SUITE 2: Camera Vector Math & Boundary Stress Testing ---")
    results = []
    
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cam_data = bpy.data.cameras.new("StressCam")
    cam_obj = bpy.data.objects.new("StressCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    
    test_cases = [
        ("Standard Perspective", (100.0, -100.0, 50.0), (0.0, 0.0, 0.0), 35.0),
        ("Extreme Close-up", (1.0, 1.0, 1.0), (0.0, 0.0, 0.0), 50.0),
        ("Extreme Distant Aerial", (2000.0, -2000.0, 1500.0), (0.0, 0.0, 0.0), 24.0),
        ("Steep Pitch Down (Nadir / Top-down)", (0.0, 0.0, 500.0), (0.0, 0.0, 0.0), 28.0),
        ("Steep Pitch Up (Zenith / Ground-up)", (0.0, 0.0, 0.0), (0.0, 0.0, 500.0), 18.0),
        ("Ultra-wide Lens 10mm", (50.0, -50.0, 20.0), (0.0, 0.0, 5.0), 10.0),
        ("Ultra-telephoto Lens 300mm", (500.0, -500.0, 200.0), (0.0, 0.0, 0.0), 300.0),
    ]
    
    for label, loc, look, lens in test_cases:
        try:
            aim_camera(cam_obj, loc, look, lens=lens)
            rot = [round(math.degrees(a), 2) for a in cam_obj.rotation_euler]
            # Check for NaN / Inf in rotation
            has_nan = any(math.isnan(a) or math.isinf(a) for a in cam_obj.rotation_euler)
            status = "FAIL" if has_nan else "PASS"
            res = {
                "case": label,
                "loc": loc,
                "look": look,
                "lens": lens,
                "euler_deg": rot,
                "has_nan": has_nan,
                "status": status
            }
            results.append(res)
            print(f"  [{status}] {label:<32}: Lens={lens}mm, RotEuler={rot}")
        except Exception as e:
            res = {"case": label, "error": str(e), "status": "FAIL"}
            results.append(res)
            print(f"  [FAIL] {label}: Exception {e}")
            
    # Adversarial Degenerate Case: Cam Loc == Look Loc (zero length vector)
    try:
        aim_camera(cam_obj, (10.0, 10.0, 10.0), (10.0, 10.0, 10.0), lens=35.0)
        has_nan = any(math.isnan(a) or math.isinf(a) for a in cam_obj.rotation_euler)
        print(f"  [WARN] Zero-distance vector: Handled without crash (has_nan={has_nan})")
    except Exception as e:
        print(f"  [NOTE] Zero-distance vector correctly raised exception: {e}")
        
    return results


def test_adversarial_cycles_configuration():
    print("\n--- TEST SUITE 3: Cycles Device & Engine Parameter Stress Testing ---")
    results = []
    
    scene = bpy.context.scene
    
    # 1. Config with sample counts
    for s in [1, 16, 64, 128, 512]:
        dev = configure_cycles(scene, samples=s)
        res = {
            "samples": s,
            "device": dev,
            "engine": scene.render.engine,
            "res": (scene.render.resolution_x, scene.render.resolution_y),
            "denoising": scene.cycles.use_denoising,
            "status": "PASS" if (scene.render.engine == "CYCLES" and scene.cycles.samples == s) else "FAIL"
        }
        results.append(res)
        print(f"  [{res['status']}] Sample Count={s}: Device={dev}, Res={res['res']}, Denoise={res['denoising']}")
        
    return results


def test_adversarial_probe_png():
    print("\n--- TEST SUITE 4: Image Probe Boundary & Assertion Testing ---")
    results = []
    
    tmp_dir = tempfile.mkdtemp(prefix="cyra_stress_")
    try:
        # Case 1: Non-existent file
        pr_missing = probe_png(os.path.join(tmp_dir, "nonexistent.png"), "missing")
        status_missing = "PASS" if not pr_missing["ok"] else "FAIL"
        results.append({"case": "Missing File", "status": status_missing, "notes": pr_missing["notes"]})
        print(f"  [{status_missing}] Missing File Check: ok={pr_missing['ok']} (Caught: {pr_missing['notes']})")
        
        # Case 2: Blown White Image (mean luma 1.0)
        blown_path = os.path.join(tmp_dir, "blown.png")
        img_blown = bpy.data.images.new("BlownTest", 64, 64, alpha=True)
        img_blown.pixels = [1.0, 1.0, 1.0, 1.0] * (64 * 64)
        img_blown.filepath_raw = blown_path
        img_blown.file_format = "PNG"
        img_blown.save()
        bpy.data.images.remove(img_blown)
        
        pr_blown = probe_png(blown_path, "blown")
        status_blown = "PASS" if not pr_blown["ok"] and "blown" in str(pr_blown["notes"]) else "FAIL"
        results.append({"case": "Blown White Frame", "status": status_blown, "mean_luma": pr_blown.get("mean_luma"), "notes": pr_blown["notes"]})
        print(f"  [{status_blown}] Blown White Frame Check: ok={pr_blown['ok']}, luma={pr_blown.get('mean_luma')} (Flagged: {pr_blown['notes']})")
        
        # Case 3: Pitch Black Image (mean luma 0.0)
        black_path = os.path.join(tmp_dir, "black.png")
        img_black = bpy.data.images.new("BlackTest", 64, 64, alpha=True)
        img_black.pixels = [0.0, 0.0, 0.0, 1.0] * (64 * 64)
        img_black.filepath_raw = black_path
        img_black.file_format = "PNG"
        img_black.save()
        bpy.data.images.remove(img_black)
        
        pr_black = probe_png(black_path, "black")
        status_black = "PASS" if not pr_black["ok"] and "dark" in str(pr_black["notes"]) else "FAIL"
        results.append({"case": "Pitch Black Frame", "status": status_black, "mean_luma": pr_black.get("mean_luma"), "notes": pr_black["notes"]})
        print(f"  [{status_black}] Pitch Black Frame Check: ok={pr_black['ok']}, luma={pr_black.get('mean_luma')} (Flagged: {pr_black['notes']})")
        
        # Case 4: Balanced Healthy Image (mean luma 0.5)
        good_path = os.path.join(tmp_dir, "good.png")
        img_good = bpy.data.images.new("GoodTest", 64, 64, alpha=True)
        img_good.pixels = [0.5, 0.5, 0.5, 1.0] * (64 * 64)
        img_good.filepath_raw = good_path
        img_good.file_format = "PNG"
        img_good.save()
        bpy.data.images.remove(img_good)
        
        pr_good = probe_png(good_path, "good")
        status_good = "PASS" if pr_good["ok"] else "FAIL"
        results.append({"case": "Healthy Frame", "status": status_good, "mean_luma": pr_good.get("mean_luma"), "notes": pr_good["notes"]})
        print(f"  [{status_good}] Healthy Balanced Frame Check: ok={pr_good['ok']}, luma={pr_good.get('mean_luma')}")
        
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)
        
    return results


def main():
    print("=" * 80)
    print("  ADVERSARIAL STRESS TEST SUITE FOR RENDERING PIPELINE & PROBES")
    print("=" * 80)
    
    r1 = test_adversarial_hdri_fallbacks()
    r2 = test_adversarial_camera_aiming()
    r3 = test_adversarial_cycles_configuration()
    r4 = test_adversarial_probe_png()
    
    stress_output = {
        "hdri_tests": r1,
        "camera_math_tests": r2,
        "cycles_config_tests": r3,
        "probe_tests": r4
    }
    
    out_json = os.path.join(PROJECT_ROOT, ".agents", "challenger_e2e_2", "adversarial_stress_test_report.json")
    import json
    with open(out_json, "w") as f:
        json.dump(stress_output, f, indent=2)
        
    print(f"\nAdversarial Stress Test Report written to: {out_json}")


if __name__ == "__main__":
    main()
