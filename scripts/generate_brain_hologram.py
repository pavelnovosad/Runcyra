import bpy
import math
import os

def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)

def create_material(name, color, metallic=0.1, roughness=0.5, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    principled = nodes.get("Principled BSDF")
    if principled:
        principled.inputs['Base Color'].default_value = color
        principled.inputs['Metallic'].default_value = metallic
        principled.inputs['Roughness'].default_value = roughness
        if emission:
            principled.inputs['Emission Color'].default_value = emission
            if 'Emission Strength' in principled.inputs:
                principled.inputs['Emission Strength'].default_value = emission_strength
    return mat

def add_metaball(family_name, location, radius):
    bpy.ops.object.metaball_add(type='BALL', radius=radius, location=location)
    obj = bpy.context.active_object
    if family_name not in bpy.data.objects:
        obj.name = family_name
    else:
        obj.name = f"{family_name}.000"  # Blender auto-names to family_name.001, etc.
    return obj

def convert_family_to_mesh(family_name, new_name, material):
    bpy.ops.object.select_all(action='DESELECT')
    obj = bpy.data.objects.get(family_name)
    if not obj:
        print(f"Error: Family master {family_name} not found!")
        return None
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    
    # Convert metaballs to mesh
    bpy.ops.object.convert(target='MESH')
    
    mesh_obj = bpy.context.active_object
    mesh_obj.name = new_name
    
    # Clean up materials and add the target material
    mesh_obj.data.materials.clear()
    if material:
        mesh_obj.data.materials.append(material)
        
    return mesh_obj

def main():
    clear_scene()
    
    # Hologram neon color scheme
    color_frontal = (0.0, 0.8, 1.0, 1.0)
    color_parietal = (0.74, 0.0, 1.0, 1.0)
    color_temporal = (1.0, 0.16, 0.52, 1.0)
    color_cerebellum = (1.0, 0.84, 0.0, 1.0)
    color_stem = (0.0, 0.9, 0.7, 1.0)
    
    # Materials with emission glows
    mat_frontal = create_material("mat_frontal", color_frontal, metallic=0.2, roughness=0.3, emission=color_frontal, emission_strength=1.5)
    mat_parietal = create_material("mat_parietal", color_parietal, metallic=0.2, roughness=0.3, emission=color_parietal, emission_strength=1.5)
    mat_temporal = create_material("mat_temporal", color_temporal, metallic=0.2, roughness=0.3, emission=color_temporal, emission_strength=1.5)
    mat_cerebellum = create_material("mat_cerebellum", color_cerebellum, metallic=0.2, roughness=0.3, emission=color_cerebellum, emission_strength=1.5)
    mat_stem = create_material("mat_stem", color_stem, metallic=0.2, roughness=0.3, emission=color_stem, emission_strength=1.5)
    
    # ------------------ metaball families ------------------
    
    # 1. Frontal Lobe (Front-Top)
    add_metaball("Frontal", (0.13, 0.22, 0.15), 0.18)
    add_metaball("Frontal", (-0.13, 0.22, 0.15), 0.18)
    add_metaball("Frontal", (0.08, 0.12, 0.22), 0.16)
    add_metaball("Frontal", (-0.08, 0.12, 0.22), 0.16)
    
    # 2. Parietal Lobe (Back-Top)
    add_metaball("Parietal", (0.12, -0.15, 0.20), 0.19)
    add_metaball("Parietal", (-0.12, -0.15, 0.20), 0.19)
    add_metaball("Parietal", (0.08, -0.02, 0.24), 0.16)
    add_metaball("Parietal", (-0.08, -0.02, 0.24), 0.16)
    
    # 3. Temporal Lobe (Front-Sides)
    add_metaball("Temporal", (0.20, 0.05, -0.05), 0.15)
    add_metaball("Temporal", (-0.20, 0.05, -0.05), 0.15)
    add_metaball("Temporal", (0.18, 0.15, 0.02), 0.13)
    add_metaball("Temporal", (-0.18, 0.15, 0.02), 0.13)
    
    # 4. Cerebellum (Back-Bottom)
    add_metaball("Cerebellum", (0.13, -0.24, -0.12), 0.15)
    add_metaball("Cerebellum", (-0.13, -0.24, -0.12), 0.15)
    add_metaball("Cerebellum", (0.07, -0.30, -0.14), 0.12)
    add_metaball("Cerebellum", (-0.07, -0.30, -0.14), 0.12)
    
    # 5. Brain Stem (Center-Bottom)
    add_metaball("Stem", (0.0, -0.05, -0.08), 0.11)
    add_metaball("Stem", (0.0, -0.06, -0.18), 0.09)
    add_metaball("Stem", (0.0, -0.07, -0.28), 0.07)
    
    # Convert families to meshes
    convert_family_to_mesh("Frontal", "FrontalLobe", mat_frontal)
    convert_family_to_mesh("Parietal", "ParietalLobe", mat_parietal)
    convert_family_to_mesh("Temporal", "TemporalLobe", mat_temporal)
    convert_family_to_mesh("Cerebellum", "CerebellumLobe", mat_cerebellum)
    convert_family_to_mesh("Stem", "BrainStem", mat_stem)
    
    # Export to GLB
    export_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "../assets/models/brain_hologram.glb"))
    os.makedirs(os.path.dirname(export_path), exist_ok=True)
    
    print(f"Exporting brain hologram model to {export_path}...")
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        use_selection=False,
        export_materials='EXPORT'
    )
    print("Done!")

if __name__ == "__main__":
    main()
