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

def add_sphere(name, radius, location):
    # Low-poly: segments=12, ring_count=6 instead of 32/16
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.name = name
    return obj

def add_cylinder_between_points(name, p1, p2, radius):
    dx = p2[0] - p1[0]
    dy = p2[1] - p1[1]
    dz = p2[2] - p1[2]
    dist = math.sqrt(dx*dx + dy*dy + dz*dz)
    
    loc = ((p1[0]+p2[0])/2, ((p1[1]+p2[1])/2), ((p1[2]+p2[2])/2))
    
    phi = math.atan2(dy, dx)
    theta = math.acos(dz / dist) if dist > 0 else 0
    
    # Low-poly: vertices=8 instead of 32
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=dist, location=loc, rotation=(0, theta, phi))
    obj = bpy.context.active_object
    obj.name = name
    return obj

def main():
    clear_scene()
    
    # Futuristic cyber neon colors
    cyan = (0.0, 1.0, 0.8, 1.0)
    purple = (0.74, 0.0, 1.0, 1.0)
    pink = (1.0, 0.16, 0.52, 1.0)
    
    mat_strand_a = create_material("mat_strand_a", cyan, metallic=0.3, roughness=0.3, emission=cyan, emission_strength=1.5)
    mat_strand_b = create_material("mat_strand_b", purple, metallic=0.3, roughness=0.3, emission=purple, emission_strength=1.5)
    mat_base_pair = create_material("mat_base_pair", pink, metallic=0.2, roughness=0.4, emission=pink, emission_strength=1.0)
    
    r = 0.22         # Helix radius
    height = 1.4     # Helix height
    steps = 42       # Total spheres per strand
    turns = 2.5      # Total helical turns
    
    strand_a_objs = []
    strand_b_objs = []
    base_pair_objs = []
    
    for i in range(steps):
        t = i / (steps - 1)
        z = -height / 2 + t * height
        theta = t * turns * 2 * math.pi
        
        p1 = (r * math.cos(theta), r * math.sin(theta), z)
        p2 = (-r * math.cos(theta), -r * math.sin(theta), z)
        
        # Add backbone spheres
        obj_a = add_sphere(f"StrandA_{i:02d}", 0.035, p1)
        strand_a_objs.append(obj_a)
        
        obj_b = add_sphere(f"StrandB_{i:02d}", 0.035, p2)
        strand_b_objs.append(obj_b)
        
        # Add base pair cylinder (only at every step, or skip first/last)
        if i > 0 and i < steps - 1:
            obj_bp = add_cylinder_between_points(f"BasePair_{i:02d}", p1, p2, 0.012)
            base_pair_objs.append(obj_bp)
            
    # Join Strand A spheres
    bpy.ops.object.select_all(action='DESELECT')
    for o in strand_a_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = strand_a_objs[0]
    bpy.ops.object.join()
    strand_a_mesh = bpy.context.active_object
    strand_a_mesh.name = "StrandA"
    strand_a_mesh.data.materials.clear()
    strand_a_mesh.data.materials.append(mat_strand_a)
    
    # Join Strand B spheres
    bpy.ops.object.select_all(action='DESELECT')
    for o in strand_b_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = strand_b_objs[0]
    bpy.ops.object.join()
    strand_b_mesh = bpy.context.active_object
    strand_b_mesh.name = "StrandB"
    strand_b_mesh.data.materials.clear()
    strand_b_mesh.data.materials.append(mat_strand_b)
    
    # Join Base Pair cylinders
    bpy.ops.object.select_all(action='DESELECT')
    for o in base_pair_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = base_pair_objs[0]
    bpy.ops.object.join()
    base_pair_mesh = bpy.context.active_object
    base_pair_mesh.name = "BasePairs"
    base_pair_mesh.data.materials.clear()
    base_pair_mesh.data.materials.append(mat_base_pair)
    
    # Export to GLB
    export_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "../assets/models/dna_helix.glb"))
    os.makedirs(os.path.dirname(export_path), exist_ok=True)
    
    print(f"Exporting DNA helix model to {export_path}...")
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        use_selection=False,
        export_materials='EXPORT'
    )
    print("Done!")

if __name__ == "__main__":
    main()
