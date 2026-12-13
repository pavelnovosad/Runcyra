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
    
    # Neon color scheme
    red_glow = (1.0, 0.24, 0.0, 1.0)
    cyan_glow = (0.0, 0.9, 1.0, 1.0)
    
    mat_heart_body = create_material("mat_heart_body", red_glow, metallic=0.2, roughness=0.3, emission=red_glow, emission_strength=1.5)
    mat_aorta = create_material("mat_aorta", cyan_glow, metallic=0.2, roughness=0.3, emission=cyan_glow, emission_strength=1.2)
    
    # 1. Heart Body metaball family (tilted pear shape representing ventricles and atria)
    add_metaball("HeartBody", (0.0, 0.0, 0.0), 0.22)
    add_metaball("HeartBody", (0.0, 0.08, 0.08), 0.18)
    add_metaball("HeartBody", (-0.06, 0.0, -0.06), 0.15)
    add_metaball("HeartBody", (0.06, -0.04, -0.14), 0.14)
    add_metaball("HeartBody", (0.0, -0.08, -0.22), 0.11)  # Apex of the heart pointing down/left
    
    # 2. Aorta metaball family (curved tube arching from top)
    add_metaball("Aorta", (0.04, 0.06, 0.16), 0.045)
    add_metaball("Aorta", (0.06, 0.05, 0.22), 0.045)
    add_metaball("Aorta", (0.04, 0.02, 0.27), 0.043)
    add_metaball("Aorta", (-0.01, 0.0, 0.28), 0.041)
    add_metaball("Aorta", (-0.06, 0.0, 0.25), 0.040)
    add_metaball("Aorta", (-0.08, -0.02, 0.18), 0.038)
    add_metaball("Aorta", (-0.09, -0.03, 0.08), 0.038)
    
    # Convert families to meshes
    convert_family_to_mesh("HeartBody", "HeartBody", mat_heart_body)
    convert_family_to_mesh("Aorta", "Aorta", mat_aorta)
    
    # Export to GLB
    export_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "../assets/models/heart_hologram.glb"))
    os.makedirs(os.path.dirname(export_path), exist_ok=True)
    
    print(f"Exporting heart hologram model to {export_path}...")
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        use_selection=False,
        export_materials='EXPORT'
    )
    print("Done!")

if __name__ == "__main__":
    main()
