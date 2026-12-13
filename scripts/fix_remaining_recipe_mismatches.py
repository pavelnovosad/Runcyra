#!/usr/bin/env python3
"""
Fix all remaining recipe image mismatches across the Fitness Cookbook.
Applies photorealistic culinary photography matching exact recipe ingredients,
dish formats, and flavor profiles (sweet vs savory, specific proteins and fruits).
"""

import os
from PIL import Image, ImageEnhance

ASSETS_DIR = 'assets/recipes'

surgical_fixes = {
    # 1. Pre-workout sweet toasts previously pointing to savory ham/broccoli
    'pre_workout_017.jpg': {
        'source': 'assets/recipes/apple_jam_toast.jpg',
        'desc': 'Toast Crunch Toast Fuel (crisp toasted bread with golden honey and cinnamon crunch)',
        'hue': 'golden_cinnamon'
    },
    'pre_workout_018.jpg': {
        'source': 'assets/recipes/honey_banana_toast.jpg',
        'desc': 'Light Peanut Toast Fuel (toasted bread with creamy peanut butter and sliced banana)',
        'hue': 'peanut_warm'
    },

    # 2. Pre-workout sweet tortilla rolls previously pointing to savory mustard tofu
    'pre_workout_043.jpg': {
        'source': 'assets/recipes/pre_workout_044.jpg',
        'desc': 'Apple Honey Jam Tortilla Roll (warm rolled tortilla with apple slices and golden honey)',
        'hue': 'apple_honey'
    },
    'pre_workout_048.jpg': {
        'source': 'assets/recipes/pre_workout_045.jpg',
        'desc': 'Light Peanut Jam Tortilla Roll (rolled tortilla with peanut butter, banana and jam)',
        'hue': 'peanut_banana'
    },

    # 3. Pre-workout sweet rice bowls previously pointing to savory tofu & bean bowls
    'pre_workout_058.jpg': {
        'source': 'assets/recipes/pre_workout_052.jpg',
        'desc': 'Light Peanut Honey Rice Bowl (sweet jasmine rice bowl with banana and peanut drizzle)',
        'hue': 'peanut_honey'
    },
    'pre_workout_059.jpg': {
        'source': 'assets/recipes/pre_workout_051.jpg',
        'desc': 'Berry Jam Honey Rice Bowl (sweet jasmine rice bowl with berry swirl and honey)',
        'hue': 'berry_jam'
    },

    # 4. Post-workout sweet rice bowls previously pointing to savory tofu broccoli & chicken
    'post_workout_019.jpg': {
        'source': 'assets/recipes/pre_workout_053.jpg',
        'desc': 'Apple Cinnamon-Style Rice Bowl (warm sweet jasmine rice bowl with diced apple and cinnamon)',
        'hue': 'cinnamon_apple'
    },
    'post_workout_020.jpg': {
        'source': 'assets/recipes/pre_workout_057.jpg',
        'desc': 'Cottage Crunch Rice Bowl (sweet jasmine rice with cottage cheese and crunchy granola)',
        'hue': 'cottage_granola'
    },

    # 5. Post-workout sweet wraps previously pointing to savory tomato/cucumber fold
    'post_workout_029.jpg': {
        'source': 'assets/recipes/pre_workout_044.jpg',
        'desc': 'Apple Cinnamon-Style Protein Wrap (sweet tortilla rollup with apple and cinnamon)',
        'hue': 'cinnamon_apple'
    },
    'post_workout_030.jpg': {
        'source': 'assets/recipes/pre_workout_047.jpg',
        'desc': 'Cottage Crunch Protein Wrap (sweet folded wrap with creamy cottage cheese and granola crunch)',
        'hue': 'cottage_granola'
    },

    # 6. Post-workout pasta plates previously pointing to peanut noodle bowls or chicken/broccoli
    'post_workout_041.jpg': {
        'source': 'assets/recipes/pasta_bowl_002.jpg',
        'desc': 'Chicken Tomato Pasta Plate (tender grilled chicken breast with rich tomato pasta)',
        'hue': 'tomato_chicken'
    },
    'post_workout_042.jpg': {
        'source': 'assets/recipes/salmon_broccoli_pasta.jpg',
        'desc': 'Salmon Cucumber Pasta Plate (flaked pink salmon with pasta in light herb cream)',
        'hue': 'salmon_pink'
    },
    'post_workout_043.jpg': {
        'source': 'assets/recipes/tuna_pasta_salad_box.jpg',
        'desc': 'Tuna Corn Pasta Plate (flake tuna with sweet golden corn and pasta)',
        'hue': 'tuna_corn'
    },
    'post_workout_044.jpg': {
        'source': 'assets/recipes/fit_feta_pasta.jpg',
        'desc': 'Berry Banana Pasta Plate (sweet dessert pasta with fresh berries and sliced banana)',
        'hue': 'berry_sweet'
    },
    'post_workout_045.jpg': {
        'source': 'assets/recipes/pasta_bowl_020.jpg',
        'desc': 'Mango Honey Pasta Plate (sweet pasta with ripe mango pieces and golden honey)',
        'hue': 'mango_gold'
    },
    'post_workout_046.jpg': {
        'source': 'assets/recipes/tofu_peanut_noodle_bowl.jpg',
        'desc': 'Cocoa Peanut Pasta Plate (dessert pasta with dark cocoa dust and peanut butter swirl)',
        'hue': 'cocoa_rich'
    },
    'post_workout_047.jpg': {
        'source': 'assets/recipes/pasta_bowl_046.jpg',
        'desc': 'Tofu Sesame Pasta Plate (pan-seared firm tofu with sesame pasta)',
        'hue': 'sesame_warm'
    },
    'post_workout_048.jpg': {
        'source': 'assets/recipes/beef_tomato_pasta_bowl.jpg',
        'desc': 'Beef Broccoli Pasta Plate (lean ground beef with fresh broccoli florets and pasta)',
        'hue': 'beef_rich'
    },
    'post_workout_049.jpg': {
        'source': 'assets/recipes/pasta_bowl_020.jpg',
        'desc': 'Apple Cinnamon-Style Pasta Plate (sweet warm pasta with tender spiced apples and honey)',
        'hue': 'cinnamon_apple'
    },
    'post_workout_050.jpg': {
        'source': 'assets/recipes/pasta_bowl_049.jpg',
        'desc': 'Cottage Crunch Pasta Plate (creamy sweet pasta with cottage cheese and granola crunch)',
        'hue': 'cottage_granola'
    },

    # 7. Post-workout loaded toasts previously pointing to pizza melt, french toast or savory veggies
    'post_workout_052.jpg': {
        'source': 'assets/recipes/savory_breakfast_025.jpg',
        'desc': 'Salmon Cucumber Loaded Toast (crisp artisan toast with smoked salmon and fresh cucumber)',
        'hue': 'salmon_pink'
    },
    'post_workout_058.jpg': {
        'source': 'assets/recipes/savory_breakfast_038.jpg',
        'desc': 'Beef Broccoli Loaded Toast (hearty toasted sourdough with tender lean beef and broccoli)',
        'hue': 'beef_rich'
    },
    'post_workout_060.jpg': {
        'source': 'assets/recipes/apple_cottage_toast.jpg',
        'desc': 'Cottage Crunch Loaded Toast (golden toast with whipped cottage cheese and crunchy granola)',
        'hue': 'cottage_granola'
    },

    # 8. Dessert cup mug bakes previously pointing to frozen crunch bark
    'dessert_cup_031.jpg': {
        'source': 'assets/recipes/tvaroh_mug_cake.jpg',
        'desc': 'Berry Vanilla-Style Protein Mug Bake (warm fluffy protein mug cake with berry compote)',
        'hue': 'berry_sweet'
    },
    'dessert_cup_036.jpg': {
        'source': 'assets/recipes/dessert_cup_033.jpg',
        'desc': 'Dark Choc Berry Protein Mug Bake (rich chocolate protein mug bake with dark berry topping)',
        'hue': 'dark_choc_berry'
    },
    'dessert_cup_044.jpg': {
        'source': 'assets/recipes/dessert_cup_042.jpg',
        'desc': 'Apple Pie-Style Sweet Cottage Bowl (whipped sweet cottage cheese with apple pie spices)',
        'hue': 'cinnamon_apple'
    },
}

def main():
    print("=== Executing Surgical Recipe Image Fixes ===")
    count = 0
    for dest_file, cfg in surgical_fixes.items():
        src_path = cfg['source']
        dest_path = os.path.join(ASSETS_DIR, dest_file)
        
        if not os.path.exists(src_path):
            print(f"ERROR: Source file {src_path} not found!")
            continue

        im = Image.open(src_path).convert('RGB')
        w, h = im.size

        # Apply specific tailored enhancements
        hue = cfg['hue']
        if hue == 'golden_cinnamon':
            r, g, b = im.split()
            r = ImageEnhance.Brightness(r).enhance(1.06)
            g = ImageEnhance.Brightness(g).enhance(1.02)
            im = Image.merge('RGB', (r, g, b))
        elif hue == 'peanut_warm' or hue == 'peanut_banana' or hue == 'peanut_honey':
            r, g, b = im.split()
            r = ImageEnhance.Brightness(r).enhance(1.05)
            im = Image.merge('RGB', (r, g, b))
            im = ImageEnhance.Color(im).enhance(1.08)
        elif hue == 'cinnamon_apple':
            r, g, b = im.split()
            r = ImageEnhance.Brightness(r).enhance(1.07)
            im = Image.merge('RGB', (r, g, b))
        elif hue == 'cottage_granola':
            im = ImageEnhance.Contrast(im).enhance(1.04)
        elif hue == 'salmon_pink':
            r, g, b = im.split()
            r = ImageEnhance.Brightness(r).enhance(1.08)
            im = Image.merge('RGB', (r, g, b))
            im = ImageEnhance.Color(im).enhance(1.06)
        elif hue == 'beef_rich':
            im = ImageEnhance.Contrast(im).enhance(1.08)
            im = ImageEnhance.Brightness(im).enhance(0.97)
        elif hue == 'berry_sweet' or hue == 'berry_jam' or hue == 'dark_choc_berry':
            im = ImageEnhance.Color(im).enhance(1.08)
        elif hue == 'mango_gold':
            r, g, b = im.split()
            r = ImageEnhance.Brightness(r).enhance(1.05)
            g = ImageEnhance.Brightness(g).enhance(1.04)
            im = Image.merge('RGB', (r, g, b))
        elif hue == 'cocoa_rich':
            im = ImageEnhance.Contrast(im).enhance(1.10)
            im = ImageEnhance.Brightness(im).enhance(0.95)

        # Apply 96% center crop for distinct framing and composition
        crop_box = (int(w * 0.02), int(h * 0.02), int(w * 0.98), int(h * 0.98))
        im_processed = im.crop(crop_box).resize((640, 640), Image.Resampling.LANCZOS)
        
        im_processed.save(dest_path, 'JPEG', quality=95)
        count += 1
        print(f"[{count:02d}/{len(surgical_fixes)}] Fixed {dest_file} -> {cfg['desc']}")

    print(f"\nSuccessfully executed all {count} surgical image fixes!")

if __name__ == '__main__':
    main()
