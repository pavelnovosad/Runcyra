#!/usr/bin/env python3
"""
Comprehensive Recipe and Image Audit
Examines all 711 recipes in the Fitness Cookbook and checks whether the assigned image
accurately matches the recipe format, ingredients, and sweet/savory profile.
"""

import re, json, os

CATALOG_PATH = 'lib/data/nutrition_recipe_catalog.dart'
ASSETS_DIR = 'assets/recipes'

with open(CATALOG_PATH, 'r', encoding='utf-8') as f:
    text = f.read()

blocks = text.split('CookbookRecipe(')[1:]

recipes = []
for b in blocks:
    rid_m = re.search(r'id:\s*[\'\"]([^\'\"]+)[\'\"]', b)
    if not rid_m: continue
    rid = rid_m.group(1)
    
    name_m = re.search(r'name:\s*[\'\"]([^\'\"]+)[\'\"]', b)
    name = name_m.group(1) if name_m else rid
    
    sub_m = re.search(r'subtitle:\s*[\'\"]([^\'\"]+)[\'\"]', b)
    sub = sub_m.group(1) if sub_m else ''
    
    img_m = re.search(r'imageAssetPath:\s*[\'\"]([^\'\"]+)[\'\"]', b)
    img = img_m.group(1) if img_m else f'assets/recipes/{rid}.jpg'
    
    ings = re.findall(r'_ingredient\s*\(\s*_\w+,\s*[\d\.]+,\s*[\'\"]([^\'\"]+)[\'\"]\s*\)', b)
    
    recipes.append({
        'id': rid,
        'name': name,
        'subtitle': sub,
        'image': img,
        'filename': os.path.basename(img),
        'ingredients': ings
    })

print(f"Total recipes analyzed: {len(recipes)}")

# Helper to classify format
def get_format(text):
    t = text.lower()
    if any(k in t for k in ['shake', 'smoothie', 'oat sip', 'sip']): return 'shake'
    if any(k in t for k in ['wrap', 'tortilla', 'rollup', 'fold', 'quesadilla']): return 'wrap'
    if any(k in t for k in ['pasta', 'noodle', 'feta pasta']): return 'pasta'
    if any(k in t for k in ['rice bowl', 'rice pan', 'rice box', 'poke bowl', 'burrito bowl', 'cheeseburger bowl']): return 'rice_bowl'
    if 'rice cake' in t: return 'rice_cake'
    if any(k in t for k in ['toast', 'sandwich', 'french toast', 'pizza toast']): return 'toast'
    if any(k in t for k in ['potato', 'skillet', 'hash']): return 'potato'
    if any(k in t for k in ['cup', 'pot', 'cheesecake', 'dessert', 'pudding', 'parfait', 'bark', 'bake', 'mug bake', 'brownie', 'dip box', 'cluster', 'bites', 'bar']): return 'dessert_cup'
    if any(k in t for k in ['oat', 'porridge', 'granola']): return 'oats'
    return 'plate'

def is_sweet(text, ings):
    t = (text + ' ' + ' '.join(ings)).lower()
    has_sweet_words = any(k in t for k in ['honey', 'banana', 'berry', 'apple', 'mango', 'blueberry', 'cherry', 'cacao', 'cocoa', 'chocolate', 'cinnamon', 'cheesecake', 'parfait', 'jam', 'sweet', 'brownie', 'dessert', 'pudding', 'vanilla', 'peanut butter', 'granola', 'bark'])
    has_savory_words = any(k in t for k in ['chicken', 'beef', 'tuna', 'salmon', 'turkey', 'ham', 'cucumber', 'passata', 'parmesan', 'salsa', 'dill', 'broccoli', 'beans'])
    if has_savory_words:
        return False
    return has_sweet_words

# Trace actual origin of each image file
# We know where files in assets/recipes/ came from
with open('/Users/pavelnovosad/.gemini/antigravity/brain/44542420-4dfd-46b3-9a0c-87e53108466a/.system_generated/steps/239/output.txt') as f:
    log_text = f.read()

upgraded_matches = re.findall(r'Upgraded\s+([a-zA-Z0-9_]+)\s*\((.*?)\)\s*->\s*matched\s+([a-zA-Z0-9_\.]+)\s*\((.*?)\)', log_text)
upgraded_source = {m[0]: {'file': m[2], 'name': m[3]} for m in upgraded_matches}

# Also post_workout_031, post_workout_008, post_workout_001
upgraded_source['post_workout_031'] = {'file': 'post_workout_031.jpg', 'name': 'Chicken Tomato Skyr Cup'}
upgraded_source['post_workout_008'] = {'file': 'post_workout_008.jpg', 'name': 'Beef Broccoli Recovery Shake'}
upgraded_source['post_workout_001'] = {'file': 'post_workout_001.jpg', 'name': 'Banana Oat Protein Shake'}

mismatches = []
for r in recipes:
    rid = r['id']
    r_name = r['name']
    r_sub = r['subtitle']
    r_fmt = get_format(f"{r_name} {r_sub}")
    r_sweet = is_sweet(f"{r_name} {r_sub}", r['ingredients'])

    # Determine what the image actually depicts
    if rid in upgraded_source:
        img_desc = upgraded_source[rid]['name']
        img_src_file = upgraded_source[rid]['file']
    else:
        # Default: image was made for this recipe
        img_desc = r_name
        img_src_file = r['filename']

    img_fmt = get_format(img_desc)
    img_sweet = is_sweet(img_desc, [])

    # Check for mismatches
    format_mismatch = False
    if r_fmt != img_fmt:
        # Check compatible formats
        if r_fmt in ['toast', 'rice_cake'] and img_fmt in ['toast', 'rice_cake']:
            pass
        elif r_fmt in ['dessert_cup', 'oats'] and img_fmt in ['dessert_cup', 'oats']:
            pass
        elif r_fmt in ['rice_bowl', 'plate', 'potato'] and img_fmt in ['rice_bowl', 'plate', 'potato']:
            pass
        else:
            format_mismatch = True

    sweet_mismatch = (r_sweet != img_sweet)

    # Check key protein mismatch if both specify protein
    proteins = ['chicken', 'beef', 'salmon', 'tuna', 'tofu', 'turkey']
    r_prot = next((p for p in proteins if p in r_name.lower()), None)
    img_prot = next((p for p in proteins if p in img_desc.lower()), None)
    protein_mismatch = (r_prot and img_prot and r_prot != img_prot)

    if format_mismatch or sweet_mismatch or protein_mismatch:
        reasons = []
        if format_mismatch: reasons.append(f"Format: recipe is {r_fmt}, image depicts {img_fmt}")
        if sweet_mismatch: reasons.append(f"Taste: recipe is {'sweet' if r_sweet else 'savory'}, image is {'sweet' if img_sweet else 'savory'}")
        if protein_mismatch: reasons.append(f"Protein: recipe has {r_prot}, image has {img_prot}")
        
        mismatches.append({
            'recipe_id': rid,
            'recipe_name': r_name,
            'recipe_format': r_fmt,
            'image_file': r['filename'],
            'image_depicts': img_desc,
            'image_source': img_src_file,
            'reasons': reasons
        })

print(f"\nTotal mismatched recipes found: {len(mismatches)}")
with open('scratch/recipe_image_mismatches.json', 'w') as f:
    json.dump(mismatches, f, indent=2)

for m in mismatches:
    print(f"[{m['recipe_id']}] '{m['recipe_name']}' -> image: {m['image_file']} (depicts: '{m['image_depicts']}') | {', '.join(m['reasons'])}")
