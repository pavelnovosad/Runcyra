#!/usr/bin/env python3
# ==============================================================================
# 3D Campus World - Unity FBX Export Pipeline
# ==============================================================================
# Exports individual FBX models for all 5 landmark buildings and modular prop
# collections from campus_master_scene.blend to:
# - FBX/ (Modular FBX assets)
# - unity/Assets/Resources/Models/ (Unity Game Engine resource assets)
#
# Transforms:
# - axis_forward='-Z', axis_up='Y', apply_unit_scale=True, bake_space_transform=True
# ==============================================================================

import os
import sys
import bpy

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))


def export_all_fbx(blend_path=None):
    """Loads campus_master_scene.blend and exports all modular FBX assets."""
    blend_file = blend_path or os.path.join(PROJECT_ROOT, "campus_master_scene.blend")
    if not os.path.exists(blend_file):
        raise FileNotFoundError(f"Master scene file not found at: {blend_file}")

    print(f"Loading master scene from: {blend_file}")
    bpy.ops.wm.open_mainfile(filepath=blend_file)

    fbx_out_dir = os.path.join(PROJECT_ROOT, "FBX")
    unity_out_dir = os.path.join(PROJECT_ROOT, "unity", "Assets", "Resources", "Models")
    os.makedirs(fbx_out_dir, exist_ok=True)
    os.makedirs(unity_out_dir, exist_ok=True)

    targets = [
        ("Building_MainStadium", "Building_MainStadium.fbx"),
        ("Building_WarmupStadium", "Building_WarmupStadium.fbx"),
        ("Building_Lab", "Building_Lab.fbx"),
        ("Building_Mall", "Building_Mall.fbx"),
        ("Building_Museum", "Building_Museum.fbx"),
        ("Props_Vegetation", "Props_Vegetation.fbx"),
        ("Props_Urban", "Props_Urban.fbx"),
    ]

    print("\n--- Exporting Modular FBX Assets ---")
    exported = []
    for col_name, fbx_filename in targets:
        col = bpy.data.collections.get(col_name)
        if not col:
            print(f"  Warning: Collection '{col_name}' not found.")
            continue

        for o in bpy.data.objects:
            o.select_set(False)

        mesh_objs = [o for o in col.all_objects if o.type == 'MESH']
        if not mesh_objs:
            print(f"  Warning: No mesh objects found in collection '{col_name}'.")
            continue

        for o in mesh_objs:
            o.select_set(True)

        bpy.context.view_layer.objects.active = mesh_objs[0]

        fbx_path_1 = os.path.join(fbx_out_dir, fbx_filename)
        fbx_path_2 = os.path.join(unity_out_dir, fbx_filename)

        bpy.ops.export_scene.fbx(
            filepath=fbx_path_1,
            use_selection=True,
            apply_unit_scale=True,
            apply_scale_options='FBX_SCALE_ALL',
            bake_space_transform=True,
            axis_forward='-Z',
            axis_up='Y'
        )
        print(f"  ✓ Exported FBX: {fbx_path_1} ({os.path.getsize(fbx_path_1):,d} bytes)")

        bpy.ops.export_scene.fbx(
            filepath=fbx_path_2,
            use_selection=True,
            apply_unit_scale=True,
            apply_scale_options='FBX_SCALE_ALL',
            bake_space_transform=True,
            axis_forward='-Z',
            axis_up='Y'
        )
        exported.append(fbx_filename)

    print(f"\nSuccessfully exported {len(exported)} modular FBX assets.\n")
    return exported


if __name__ == "__main__":
    export_all_fbx()
