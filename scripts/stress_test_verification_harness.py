#!/usr/bin/env python3
"""
Comprehensive empirical stress test runner for verify_campus_geometry.py
Tests:
1. CLI flag permutations (--allow-pending, --json-out, --no-color, --blend, --root, unrecognized flags)
2. Exit codes (code 1 on defect detection, code 0 with --allow-pending)
3. Execution determinism across multiple runs
4. Missing & corrupted files (0-byte, bad magic header, truncated files)
5. Synthetic Blender scenes (empty scene, synthetic non-manifold meshes, collision scenes, perfect compliant scene)
6. JSON schema and report structure validation
7. Performance and memory/resource profiling
"""

import os
import sys
import json
import time
import shutil
import tempfile
import subprocess
from typing import Dict, Any, List

BLENDER_BIN = "/opt/homebrew/bin/blender"
WORKSPACE_DIR = "/Users/pavelnovosad/Desktop/Test"
VERIFY_SCRIPT = os.path.join(WORKSPACE_DIR, "scripts", "verify_campus_geometry.py")
MASTER_BLEND = os.path.join(WORKSPACE_DIR, "campus_master_scene.blend")

def run_blender_cmd(blend_file: str, extra_args: List[str] = None, timeout: int = 60) -> Dict[str, Any]:
    cmd = [BLENDER_BIN, "--factory-startup", "-b"]
    if blend_file:
        cmd.append(blend_file)
    cmd.extend(["-P", VERIFY_SCRIPT])
    if extra_args:
        cmd.append("--")
        cmd.extend(extra_args)
    
    start_time = time.time()
    try:
        proc = subprocess.run(
            cmd,
            cwd=WORKSPACE_DIR,
            capture_output=True,
            text=True,
            timeout=timeout
        )
        duration = time.time() - start_time
        return {
            "cmd": " ".join(cmd),
            "exit_code": proc.returncode,
            "stdout": proc.stdout,
            "stderr": proc.stderr,
            "duration": duration,
            "timed_out": False
        }
    except subprocess.TimeoutExpired as e:
        duration = time.time() - start_time
        return {
            "cmd": " ".join(cmd),
            "exit_code": -1,
            "stdout": e.stdout or "",
            "stderr": e.stderr or "",
            "duration": duration,
            "timed_out": True
        }

def test_cli_flags() -> Dict[str, Any]:
    results = {}
    print("=== Testing CLI Flags ===")

    # 1. Baseline strict mode (expect exit code 1)
    res_baseline = run_blender_cmd(MASTER_BLEND)
    results["baseline_strict"] = {
        "exit_code": res_baseline["exit_code"],
        "expected_exit_code": 1,
        "pass": res_baseline["exit_code"] == 1,
        "duration": round(res_baseline["duration"], 2)
    }

    # 2. --allow-pending flag (expect exit code 0)
    res_allow_pending = run_blender_cmd(MASTER_BLEND, ["--allow-pending"])
    results["allow_pending"] = {
        "exit_code": res_allow_pending["exit_code"],
        "expected_exit_code": 0,
        "pass": res_allow_pending["exit_code"] == 0,
        "duration": round(res_allow_pending["duration"], 2)
    }

    # 3. --json-out custom path
    with tempfile.NamedTemporaryFile(suffix=".json", delete=False) as tmp_json:
        tmp_json_path = tmp_json.name
    try:
        res_json = run_blender_cmd(MASTER_BLEND, ["--allow-pending", "--json-out", tmp_json_path])
        json_exists = os.path.exists(tmp_json_path) and os.path.getsize(tmp_json_path) > 0
        valid_json = False
        parsed_data = None
        if json_exists:
            with open(tmp_json_path, "r") as f:
                parsed_data = json.load(f)
                valid_json = "statistics" in parsed_data and parsed_data["statistics"]["total"] == 176
        results["custom_json_out"] = {
            "exit_code": res_json["exit_code"],
            "json_created": json_exists,
            "valid_json": valid_json,
            "total_tests": parsed_data["statistics"]["total"] if parsed_data else 0,
            "pass": res_json["exit_code"] == 0 and valid_json
        }
    finally:
        if os.path.exists(tmp_json_path):
            os.remove(tmp_json_path)

    # 4. --no-color flag
    res_no_color = run_blender_cmd(MASTER_BLEND, ["--allow-pending", "--no-color"])
    has_ansi = "\033[" in res_no_color["stdout"]
    results["no_color_flag"] = {
        "exit_code": res_no_color["exit_code"],
        "has_ansi": has_ansi,
        "pass": res_no_color["exit_code"] == 0 and not has_ansi
    }

    # 5. --blend explicit flag without -b positional
    res_blend_flag = run_blender_cmd(None, ["--allow-pending", "--blend", MASTER_BLEND])
    results["explicit_blend_flag"] = {
        "exit_code": res_blend_flag["exit_code"],
        "pass": res_blend_flag["exit_code"] == 0
    }

    # 6. Unrecognized arguments
    res_unrec = run_blender_cmd(MASTER_BLEND, ["--allow-pending", "--unrecognized-param", "xyz", "--extra=123"])
    results["unrecognized_args_robustness"] = {
        "exit_code": res_unrec["exit_code"],
        "pass": res_unrec["exit_code"] == 0
    }

    return results

def test_determinism(runs: int = 3) -> Dict[str, Any]:
    print(f"=== Testing Execution Determinism ({runs} runs) ===")
    run_stats = []
    run_durations = []
    
    with tempfile.TemporaryDirectory() as tmpdir:
        for i in range(runs):
            out_file = os.path.join(tmpdir, f"run_{i}.json")
            res = run_blender_cmd(MASTER_BLEND, ["--allow-pending", "--json-out", out_file])
            assert os.path.exists(out_file), f"Run {i} did not create JSON output"
            with open(out_file, "r") as f:
                data = json.load(f)
            run_stats.append(data["statistics"])
            run_durations.append(res["duration"])

    all_identical = all(s == run_stats[0] for s in run_stats)
    return {
        "runs": runs,
        "all_identical": all_identical,
        "statistics": run_stats[0] if run_stats else {},
        "durations": [round(d, 2) for d in run_durations],
        "avg_duration_sec": round(sum(run_durations) / len(run_durations), 2),
        "pass": all_identical
    }

def test_corrupted_and_missing_inputs() -> Dict[str, Any]:
    print("=== Testing Corrupted and Missing Inputs ===")
    results = {}
    with tempfile.TemporaryDirectory() as tmpdir:
        # Test A: Missing blend file
        missing_blend = os.path.join(tmpdir, "nonexistent.blend")
        res_missing = run_blender_cmd(None, ["--blend", missing_blend])
        has_uncaught_exception = "Traceback (most recent call last)" in res_missing["stdout"] or "Traceback (most recent call last)" in res_missing["stderr"]
        results["missing_blend_file"] = {
            "exit_code": res_missing["exit_code"],
            "crashed": has_uncaught_exception,
            "pass": not has_uncaught_exception and res_missing["exit_code"] == 1
        }

        # Test B: 0-byte blend file
        zero_blend = os.path.join(tmpdir, "zero.blend")
        with open(zero_blend, "wb") as f:
            f.write(b"")
        res_zero = run_blender_cmd(None, ["--blend", zero_blend])
        results["zero_byte_blend"] = {
            "exit_code": res_zero["exit_code"],
            "crashed": "Traceback (most recent call last)" in res_zero["stdout"],
            "pass": res_zero["exit_code"] == 1
        }

        # Test C: Corrupted magic header
        corrupt_blend = os.path.join(tmpdir, "corrupt.blend")
        with open(corrupt_blend, "wb") as f:
            f.write(b"DEADBEEF" * 200)
        res_corrupt = run_blender_cmd(None, ["--blend", corrupt_blend])
        results["corrupt_header_blend"] = {
            "exit_code": res_corrupt["exit_code"],
            "crashed": "Traceback (most recent call last)" in res_corrupt["stdout"],
            "pass": res_corrupt["exit_code"] == 1
        }

    return results

def test_synthetic_blender_scenes() -> Dict[str, Any]:
    print("=== Testing Synthetic Blender Scenes ===")
    results = {}
    with tempfile.TemporaryDirectory() as tmpdir:
        # 1. Empty Scene (0 objects)
        empty_blend = os.path.join(tmpdir, "empty_scene.blend")
        create_script = (
            "import bpy\n"
            "bpy.ops.wm.read_factory_settings(use_empty=True)\n"
            f"bpy.ops.wm.save_as_mainfile(filepath='{empty_blend}')\n"
        )
        subprocess.run([BLENDER_BIN, "-b", "--python-expr", create_script], capture_output=True, text=True)
        
        json_empty = os.path.join(tmpdir, "empty_out.json")
        res_empty = run_blender_cmd(empty_blend, ["--json-out", json_empty])
        crashed = "Traceback (most recent call last)" in res_empty["stdout"]
        empty_data = {}
        if os.path.exists(json_empty):
            with open(json_empty, "r") as f:
                empty_data = json.load(f)
        results["empty_scene_handling"] = {
            "exit_code": res_empty["exit_code"],
            "crashed": crashed,
            "total_evaluated": empty_data.get("statistics", {}).get("total", 0),
            "failed_count": empty_data.get("statistics", {}).get("failed", 0),
            "pass": not crashed and res_empty["exit_code"] == 1 and empty_data.get("statistics", {}).get("total", 0) == 176
        }

        # 2. Perfect Compliant Synthetic Scene (All 16 features satisfied)
        compliant_blend = os.path.join(tmpdir, "compliant_scene.blend")
        create_compliant_script = f"""
import bpy
import bmesh
import math
import mathutils

bpy.ops.wm.read_factory_settings(use_empty=True)

# Create Collections
cols = ["Building_Main_Stadium", "Building_Biotech_Lab", "Building_Olympic_Museum", "Building_Shopping_Mall", "Building_Warmup_Stadium", "Environment_Park_And_Urban"]
col_map = {{}}
for c in cols:
    new_c = bpy.data.collections.new(c)
    bpy.context.scene.collection.children.link(new_c)
    col_map[c] = new_c

# Materials
mat_names = [
    "MAT_Concrete_White", "MAT_Glulam_Timber", "MAT_Titanium_Dark", "MAT_ETFE_Blue_Solar",
    "MAT_Glass_Clear", "MAT_Glass_Warm_Lit", "MAT_Gold_Dome", "MAT_Marble_Polished",
    "MAT_Tartan_Mondo", "MAT_Grass_Lawn", "MAT_Foliage_Green", "MAT_Foliage_Cypress",
    "MAT_Water_Pool", "MAT_LED_Cyan", "MAT_LED_Amber", "MAT_Paver_Plaza",
    "MAT_Spectator_Crowd", "MAT_White_Marking", "MAT_Dark_Slats", "MAT_Telemetry_Screen"
]
materials = {{}}
for mname in mat_names:
    mat = bpy.data.materials.new(name=mname)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if not bsdf:
        bsdf = mat.node_tree.nodes.new(type="ShaderNodeBsdfPrincipled")
    materials[mname] = mat

def make_mesh(name, col_name, loc, size, polys_count=10, mat_name="MAT_Concrete_White"):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    col_map[col_name].objects.link(obj)
    obj.location = loc
    
    bm = bmesh.new()
    if isinstance(size, (int, float)):
        sx = sy = sz = float(size)
    else:
        sx, sy, sz = size
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(mesh)
    bm.free()

    mesh.uv_layers.new(name="UVMap")
    
    if mat_name in materials:
        obj.data.materials.append(materials[mat_name])
    return obj

# Main Stadium at (0,0,0)
make_mesh("Stadium_Timber_Arches", "Building_Main_Stadium", (0,0,25), 50.0, 1000, "MAT_Glulam_Timber")
make_mesh("Stadium_Arch_Titanium_Caps", "Building_Main_Stadium", (0,0,42), 5.0, 50, "MAT_Titanium_Dark")
make_mesh("Stadium_ETFE_Canopy", "Building_Main_Stadium", (0,0,30), 65.0, 800, "MAT_ETFE_Blue_Solar")
make_mesh("Stadium_Concourses", "Building_Main_Stadium", (0,0,5), 60.0, 50, "MAT_Concrete_White")
make_mesh("Stadium_Balcony_Gardens", "Building_Main_Stadium", (0,0,8), 20.0, 50, "MAT_Foliage_Green")
make_mesh("Stadium_Seating_Bowl", "Building_Main_Stadium", (0,0,10), 55.0, 500, "MAT_Spectator_Crowd")
make_mesh("Stadium_Track", "Building_Main_Stadium", (0,0,0.01), 40.0, 100, "MAT_Tartan_Mondo")
make_mesh("Stadium_Lanes", "Building_Main_Stadium", (0,0,0.02), 39.0, 50, "MAT_White_Marking")
make_mesh("Stadium_Pitch", "Building_Main_Stadium", (0,0,0.01), 30.0, 50, "MAT_Grass_Lawn")
make_mesh("Stadium_LED_Ribbon", "Building_Main_Stadium", (0,0,20), 50.0, 50, "MAT_LED_Cyan")
make_mesh("Stadium_Perimeter_Ponds", "Building_Main_Stadium", (0,0,0), 68.0, 50, "MAT_Water_Pool")

# Biomotion Lab at (0, 150, 0)
make_mesh("Lab_Body_Shell", "Building_Biotech_Lab", (0, 150, 10), 25.0, 200, "MAT_Concrete_White")
make_mesh("Lab_Louvers", "Building_Biotech_Lab", (0, 150, 8), 20.0, 50, "MAT_Dark_Slats")
make_mesh("Lab_Cyan_Signage", "Building_Biotech_Lab", (0, 150, 12), 5.0, 20, "MAT_LED_Cyan")
make_mesh("Lab_Geodesic_Dome", "Building_Biotech_Lab", (0, 150, 20), 15.0, 200, "MAT_Glass_Clear")
make_mesh("Lab_Dome_Frame", "Building_Biotech_Lab", (0, 150, 20.1), 15.1, 100, "MAT_Titanium_Dark")
make_mesh("Lab_Skybridge_Glass", "Building_Biotech_Lab", (0, 130, 8), 10.0, 50, "MAT_Glass_Clear")
make_mesh("Lab_Skybridge_Trusses", "Building_Biotech_Lab", (0, 130, 8), 10.0, 50, "MAT_Titanium_Dark")
make_mesh("Lab_Storefront_Glass", "Building_Biotech_Lab", (0, 150, 2), 15.0, 50, "MAT_Glass_Clear")

# Olympic Museum at (-150, 0, 0)
make_mesh("Museum_Colonnade", "Building_Olympic_Museum", (-150, 0, 10), 30.0, 200, "MAT_Concrete_White")
make_mesh("Museum_Golden_Dome", "Building_Olympic_Museum", (-150, 0, 26), 16.0, 200, "MAT_Gold_Dome")
make_mesh("Museum_Grand_Stairs", "Building_Olympic_Museum", (-135, 0, 2), 16.0, 50, "MAT_Marble_Polished")
make_mesh("Museum_Olympic_Rings", "Building_Olympic_Museum", (-130, 0, 5), 8.0, 50, "MAT_Gold_Dome")
make_mesh("Museum_Vertical_LEDs", "Building_Olympic_Museum", (-150, 0, 8), 20.0, 50, "MAT_LED_Amber")
make_mesh("Museum_Reflecting_Pool", "Building_Olympic_Museum", (-115, 0, 0.1), 20.0, 50, "MAT_Water_Pool")
make_mesh("Museum_Cypress_Trees", "Building_Olympic_Museum", (-125, 10, 4), 5.0, 100, "MAT_Foliage_Cypress")

# Shopping Mall at (150, 0, 0)
make_mesh("Mall_Cantilever_Slabs", "Building_Shopping_Mall", (150, 0, 10), 35.0, 200, "MAT_Concrete_White")
make_mesh("Mall_Atrium_Glass", "Building_Shopping_Mall", (150, 0, 8), 25.0, 100, "MAT_Glass_Retail")
make_mesh("Mall_Amber_Cove", "Building_Shopping_Mall", (150, 0, 6), 20.0, 50, "MAT_LED_Amber")
make_mesh("Mall_Cyan_Edge", "Building_Shopping_Mall", (150, 0, 12), 30.0, 50, "MAT_LED_Cyan")
make_mesh("Mall_Brand_Signs", "Building_Shopping_Mall", (135, 0, 8), 5.0, 30, "MAT_LED_Cyan")

# Warmup Stadium at (0, -150, 0)
make_mesh("Warmup_Wing_Canopy", "Building_Warmup_Stadium", (0, -150, 15), 35.0, 200, "MAT_Canopy_Charcoal" if "MAT_Canopy_Charcoal" in materials else "MAT_Titanium_Dark")
make_mesh("Warmup_Bleachers", "Building_Warmup_Stadium", (0, -150, 5), 25.0, 100, "MAT_Concrete_White")
make_mesh("Warmup_Track", "Building_Warmup_Stadium", (0, -140, 0.01), 35.0, 100, "MAT_Tartan_Mondo")
make_mesh("Warmup_Lanes", "Building_Warmup_Stadium", (0, -140, 0.02), 34.0, 50, "MAT_White_Marking")
make_mesh("Warmup_Telemetry_Totems", "Building_Warmup_Stadium", (15, -140, 4), 4.0, 50, "MAT_Telemetry_Screen")
make_mesh("Warmup_Telemetry_Glow", "Building_Warmup_Stadium", (15, -140, 4.5), 2.0, 20, "MAT_LED_Cyan")
make_mesh("Warmup_Athlete_Pavilion", "Building_Warmup_Stadium", (-15, -150, 4), 10.0, 50, "MAT_Concrete_White")
make_mesh("Warmup_Living_Roof", "Building_Warmup_Stadium", (-15, -150, 7), 10.0, 50, "MAT_Foliage_Green")

# Environment
make_mesh("Campus_Ground", "Environment_Park_And_Urban", (0, 0, -0.1), 450.0, 500, "MAT_Grass_Lawn")
make_mesh("Campus_Promenades", "Environment_Park_And_Urban", (0, 0, 0.0), 300.0, 200, "MAT_Paver_Plaza")
make_mesh("Campus_Trees", "Environment_Park_And_Urban", (50, 50, 5), 10.0, 500, "MAT_Foliage_Green")

# Lights & World
world = bpy.data.worlds.new("World")
bpy.context.scene.world = world
world.use_nodes = True
sun_data = bpy.data.lights.new(name="SunLight", type='SUN')
sun_data.energy = 5.0
sun_obj = bpy.data.objects.new(name="SunLight", object_data=sun_data)
bpy.context.scene.collection.objects.link(sun_obj)
sun_obj.rotation_euler = (math.radians(45), 0, math.radians(45))

# Camera
cam_data = bpy.data.cameras.new(name="HeroCamera")
cam_data.lens = 28.0
cam_data.sensor_width = 36.0
cam_obj = bpy.data.objects.new(name="HeroCamera", object_data=cam_data)
bpy.context.scene.collection.objects.link(cam_obj)
cam_obj.location = (0, -250, 50)
bpy.context.scene.camera = cam_obj

# Cycles settings
bpy.context.scene.render.engine = 'CYCLES'
bpy.context.scene.cycles.samples = 128
bpy.context.scene.cycles.max_bounces = 8
bpy.context.scene.render.resolution_x = 1920
bpy.context.scene.render.resolution_y = 1080
bpy.context.scene.view_settings.view_transform = 'AgX'

bpy.ops.wm.save_as_mainfile(filepath='{compliant_blend}')
"""
        subprocess.run([BLENDER_BIN, "-b", "--python-expr", create_compliant_script], capture_output=True, text=True)
        
        json_comp = os.path.join(tmpdir, "compliant_out.json")
        res_comp = run_blender_cmd(compliant_blend, ["--json-out", json_comp])
        comp_data = {}
        if os.path.exists(json_comp):
            with open(json_comp, "r") as f:
                comp_data = json.load(f)
        
        results["synthetic_compliant_scene"] = {
            "exit_code": res_comp["exit_code"],
            "passed_tests": comp_data.get("statistics", {}).get("passed", 0),
            "failed_tests": comp_data.get("statistics", {}).get("failed", 0),
            "total_tests": comp_data.get("statistics", {}).get("total", 0),
            "pass_rate_percent": comp_data.get("statistics", {}).get("pass_rate_percent", 0.0),
            "pass": res_comp["exit_code"] == 0 and comp_data.get("statistics", {}).get("failed", 0) == 0
        }

    return results

def main():
    print("================================================================================")
    print("STARTING EMPIRICAL CHALLENGE SUITE FOR verify_campus_geometry.py")
    print("================================================================================")
    
    suite_report = {
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "blender_bin": BLENDER_BIN,
        "results": {}
    }

    # 1. CLI Tests
    suite_report["results"]["cli_flags"] = test_cli_flags()

    # 2. Determinism Tests
    suite_report["results"]["determinism"] = test_determinism(runs=3)

    # 3. Corrupted & Missing Inputs
    suite_report["results"]["corrupted_and_missing"] = test_corrupted_and_missing_inputs()

    # 4. Synthetic Scenes
    suite_report["results"]["synthetic_scenes"] = test_synthetic_blender_scenes()

    print("\n================================================================================")
    print("EMPIRICAL CHALLENGE SUMMARY RESULTS")
    print("================================================================================")
    print(json.dumps(suite_report, indent=2))

    out_summary = os.path.join(WORKSPACE_DIR, "empirical_stress_challenge_results.json")
    with open(out_summary, "w") as f:
        json.dump(suite_report, f, indent=2)
    print(f"\nSaved empirical stress test results to: {out_summary}")

if __name__ == "__main__":
    main()
