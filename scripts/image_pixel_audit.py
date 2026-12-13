"""
Empirical Image Analysis Script for Rendered PNGs and Concept Art
Uses pure Python / Blender to inspect pixel values and image stats.
"""

import bpy
import os

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, ".."))

renders = [
    "renders/match_01_main_stadium.png",
    "renders/match_02_biomotion_lab.png",
    "renders/match_03_olympic_museum.png",
    "renders/match_04_shopping_mall.png",
    "renders/match_05_warmup_stadium.png",
    "renders/match_06_campus_aerial.png"
]

print("="*80)
print("EMPIRICAL RENDER IMAGE PIXEL & STATISTICAL AUDIT")
print("="*80)

for rpath in renders:
    full_path = os.path.join(PROJECT_ROOT, rpath)
    if not os.path.exists(full_path):
        print(f"[FAIL] Missing {rpath}")
        continue
    
    img = bpy.data.images.load(full_path)
    w, h = img.size
    pixels = list(img.pixels) # RGBA float values [0.0, 1.0]
    total_px = w * h
    
    # Calculate channel stats (sample every 10th pixel for performance)
    step = 40 # every 10th pixel (4 components per pixel)
    sampled_r = [pixels[i] for i in range(0, len(pixels), step)]
    sampled_g = [pixels[i+1] for i in range(0, len(pixels), step)]
    sampled_b = [pixels[i+2] for i in range(0, len(pixels), step)]
    sampled_a = [pixels[i+3] for i in range(0, len(pixels), step)]
    
    mean_r = sum(sampled_r) / len(sampled_r)
    mean_g = sum(sampled_g) / len(sampled_g)
    mean_b = sum(sampled_b) / len(sampled_b)
    mean_a = sum(sampled_a) / len(sampled_a)
    
    min_r, max_r = min(sampled_r), max(sampled_r)
    min_g, max_g = min(sampled_g), max(sampled_g)
    min_b, max_b = min(sampled_b), max(sampled_b)
    
    # Check if image is blank / all black / all white
    is_blank = (max_r - min_r < 0.05) and (max_g - min_g < 0.05) and (max_b - min_b < 0.05)
    
    print(f"\nImage: {os.path.basename(rpath)}")
    print(f"  Dimensions: {w}x{h}, Total Pixels: {total_px:,}")
    print(f"  Mean Color (RGB): ({mean_r:.3f}, {mean_g:.3f}, {mean_b:.3f}), Alpha: {mean_a:.3f}")
    print(f"  Dynamic Range (RGB Max): ({max_r:.3f}, {max_g:.3f}, {max_b:.3f})")
    print(f"  Dynamic Range (RGB Min): ({min_r:.3f}, {min_g:.3f}, {min_b:.3f})")
    print(f"  Blank / Flat Image Check: {'FAIL (Blank)' if is_blank else 'PASS (Rich Dynamic Visual Content)'}")
    
    bpy.data.images.remove(img)

print("\n" + "="*80)
print("CONCEPT ART REFERENCE ASSETS AUDIT")
print("="*80)
concept_art_dir = os.path.join(PROJECT_ROOT, "concept_art")
if os.path.exists(concept_art_dir):
    cfiles = sorted(os.listdir(concept_art_dir))
    print(f"Concept art files found in {concept_art_dir} ({len(cfiles)}):")
    for cf in cfiles:
        cpath = os.path.join(concept_art_dir, cf)
        if os.path.isfile(cpath):
            sz = os.path.getsize(cpath)
            print(f"  - {cf} ({sz/1024/1024:.2f} MB)")
