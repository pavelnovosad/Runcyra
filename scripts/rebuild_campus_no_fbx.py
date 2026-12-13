#!/usr/bin/env python3
"""Assemble the master campus scene without FBX export."""
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.append(SCRIPT_DIR)

from assemble_master_campus import assemble_master_campus_scene

if __name__ == "__main__":
    assemble_master_campus_scene(save_blend=True, export_fbx=False)
