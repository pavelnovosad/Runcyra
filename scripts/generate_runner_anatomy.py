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
            # Handle emission strength (API differs slightly in newer Blender versions)
            if 'Emission Strength' in principled.inputs:
                principled.inputs['Emission Strength'].default_value = emission_strength
    return mat

def add_cylinder(name, radius, depth, location, rotation=(0,0,0), material=None):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj

def add_cube(name, size, location, scale=(1,1,1), material=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size * scale[0], size * scale[1], size * scale[2])
    if material:
        obj.data.materials.append(material)
    return obj

def add_sphere(name, radius, location, material=None):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=location)
    obj = bpy.context.active_object
    obj.name = name
    if material:
        obj.data.materials.append(material)
    return obj

def main():
    clear_scene()
    
    # Define color scheme (futuristic dark/cyan theme with orange highlights)
    cyan_glow = (0.0, 0.8, 1.0, 1.0)
    dark_gray = (0.15, 0.15, 0.18, 1.0)
    dim_white = (0.6, 0.6, 0.65, 1.0)
    joint_base_color = (0.5, 0.5, 0.6, 1.0)
    
    # Materials for Muscle Groups (Gym Anatomy Atlas)
    mat_head = create_material("mat_head", dim_white)
    mat_chest = create_material("mat_chest", dark_gray)
    mat_core = create_material("mat_core", dark_gray)
    mat_back = create_material("mat_back", dark_gray)
    mat_shoulders = create_material("mat_shoulders", dark_gray)
    mat_arms = create_material("mat_arms", dark_gray)
    mat_quadriceps = create_material("mat_quadriceps", dark_gray)
    mat_hamstrings = create_material("mat_hamstrings", dark_gray)
    mat_glutes = create_material("mat_glutes", dark_gray)
    mat_calves = create_material("mat_calves", dark_gray)
    mat_feet = create_material("mat_feet", dark_gray)
    
    # Joint indicator materials (TraumaLab 3D) - start with subtle blue emission
    mat_joint_knee = create_material("mat_joint_knee", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_achilles = create_material("mat_joint_achilles", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_itband = create_material("mat_joint_itband", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_foot = create_material("mat_joint_foot", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_tibia = create_material("mat_joint_tibia", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_back = create_material("mat_joint_back", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_shoulder = create_material("mat_joint_shoulder", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_hip = create_material("mat_joint_hip", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    mat_joint_wrist = create_material("mat_joint_wrist", joint_base_color, metallic=0.8, roughness=0.2, emission=cyan_glow, emission_strength=1.0)
    
    # ------------------ HEAD & NECK ------------------
    add_sphere("Head", 0.12, (0, 1.55, 0), mat_head)
    add_cylinder("Neck", 0.05, 0.08, (0, 1.40, 0), material=mat_head)
    
    # ------------------ TORSO ------------------
    add_cube("Chest", 0.35, (0, 1.15, 0), scale=(0.9, 0.5, 0.6), material=mat_chest)
    add_cube("Core", 0.28, (0, 0.88, 0), scale=(0.8, 0.5, 0.5), material=mat_core)
    add_cube("Back", 0.35, (0, 1.10, -0.08), scale=(0.85, 0.6, 0.2), material=mat_back)
    
    # ------------------ SHOULDERS & ARMS ------------------
    add_sphere("Shoulder_L", 0.065, (-0.23, 1.22, 0), mat_shoulders)
    add_sphere("Shoulder_R", 0.065, (0.23, 1.22, 0), mat_shoulders)
    
    add_cylinder("Arm_L_Upper", 0.045, 0.22, (-0.25, 1.05, 0), rotation=(0, 0, 0.05), material=mat_arms)
    add_cylinder("Arm_R_Upper", 0.045, 0.22, (0.25, 1.05, 0), rotation=(0, 0, -0.05), material=mat_arms)
    
    add_cylinder("Arm_L_Lower", 0.04, 0.20, (-0.25, 0.82, 0), rotation=(0, 0, 0.02), material=mat_arms)
    add_cylinder("Arm_R_Lower", 0.04, 0.20, (0.25, 0.82, 0), rotation=(0, 0, -0.02), material=mat_arms)
    
    # ------------------ LEGS (Thighs, Glutes, Calves, Feet) ------------------
    # Glutes
    add_cube("Glute_L", 0.16, (-0.11, 0.62, -0.08), scale=(0.9, 0.8, 0.9), material=mat_glutes)
    add_cube("Glute_R", 0.16, (0.11, 0.62, -0.08), scale=(0.9, 0.8, 0.9), material=mat_glutes)
    
    # Quadriceps (front of thighs)
    add_cube("Quadriceps_L", 0.18, (-0.12, 0.45, 0.05), scale=(0.7, 1.5, 0.6), material=mat_quadriceps)
    add_cube("Quadriceps_R", 0.18, (0.12, 0.45, 0.05), scale=(0.7, 1.5, 0.6), material=mat_quadriceps)
    
    # Hamstrings (back of thighs)
    add_cube("Hamstrings_L", 0.18, (-0.12, 0.45, -0.06), scale=(0.68, 1.48, 0.55), material=mat_hamstrings)
    add_cube("Hamstrings_R", 0.18, (0.12, 0.45, -0.06), scale=(0.68, 1.48, 0.55), material=mat_hamstrings)
    
    # Calves (lower legs)
    add_cylinder("Calves_L", 0.055, 0.32, (-0.12, 0.15, 0), material=mat_calves)
    add_cylinder("Calves_R", 0.055, 0.32, (0.12, 0.15, 0), material=mat_calves)
    
    # Feet
    add_cube("Foot_L", 0.08, (-0.12, -0.06, 0.06), scale=(0.9, 0.6, 1.8), material=mat_feet)
    add_cube("Foot_R", 0.08, (0.12, -0.06, 0.06), scale=(0.9, 0.6, 1.8), material=mat_feet)

    # ------------------ JOINT SPHERES (TRAUMA LAB INDICATORS) ------------------
    # Spine/Back Joint
    add_sphere("Joint_Back", 0.05, (0.0, 1.0, -0.08), mat_joint_back)
    
    # Shoulder Joints
    add_sphere("Joint_Shoulder_L", 0.045, (-0.23, 1.22, 0.02), mat_joint_shoulder)
    add_sphere("Joint_Shoulder_R", 0.045, (0.23, 1.22, 0.02), mat_joint_shoulder)
    
    # Wrist Joints
    add_sphere("Joint_Wrist_L", 0.038, (-0.25, 0.70, 0.01), mat_joint_wrist)
    add_sphere("Joint_Wrist_R", 0.038, (0.25, 0.70, 0.01), mat_joint_wrist)
    
    # Hip Joints
    add_sphere("Joint_Hip_L", 0.052, (-0.12, 0.65, 0.01), mat_joint_hip)
    add_sphere("Joint_Hip_R", 0.052, (0.12, 0.65, 0.01), mat_joint_hip)
    
    # Knee Joints
    add_sphere("Joint_Knee_L", 0.05, (-0.12, 0.31, 0.02), mat_joint_knee)
    add_sphere("Joint_Knee_R", 0.05, (0.12, 0.31, 0.02), mat_joint_knee)
    
    # Tibia (Shin) Joints
    add_sphere("Joint_Tibia_L", 0.042, (-0.12, 0.18, 0.04), mat_joint_tibia)
    add_sphere("Joint_Tibia_R", 0.042, (0.12, 0.18, 0.04), mat_joint_tibia)

    # IT Band (outer thigh) joints
    add_sphere("Joint_Itband_L", 0.042, (-0.21, 0.45, 0.0), mat_joint_itband)
    add_sphere("Joint_Itband_R", 0.042, (0.21, 0.45, 0.0), mat_joint_itband)
    
    # Achilles Joints
    add_sphere("Joint_Achilles_L", 0.042, (-0.12, -0.01, -0.04), mat_joint_achilles)
    add_sphere("Joint_Achilles_R", 0.042, (0.12, -0.01, -0.04), mat_joint_achilles)
    
    # Foot Joints
    add_sphere("Joint_Foot_L", 0.042, (-0.12, -0.06, 0.10), mat_joint_foot)
    add_sphere("Joint_Foot_R", 0.042, (0.12, -0.06, 0.10), mat_joint_foot)

    # Export to GLB format
    export_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "../assets/models/runner_anatomy.glb"))
    os.makedirs(os.path.dirname(export_path), exist_ok=True)
    
    print(f"Exporting anatomy model to {export_path}...")
    bpy.ops.export_scene.gltf(
        filepath=export_path,
        export_format='GLB',
        use_selection=False,
        export_materials='EXPORT'
    )
    print("Done!")

if __name__ == "__main__":
    main()
