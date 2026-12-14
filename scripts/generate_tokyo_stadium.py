import bpy
import math
import random
import os

# Set seed for deterministic seat colors and greenery distribution
random.seed(42)

def clear_scene():
    # Foolproof database-level deletion of all objects
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        bpy.data.meshes.remove(mesh, do_unlink=True)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat, do_unlink=True)
    for cam in list(bpy.data.cameras):
        bpy.data.cameras.remove(cam, do_unlink=True)
    for light in list(bpy.data.lights):
        bpy.data.lights.remove(light, do_unlink=True)
def get_stadium_point(angle, rx, ry):
    angle = angle % (2 * math.pi)
    if ry <= rx:
        return rx * math.cos(angle), ry * math.sin(angle)
    
    # We use a single master reference geometry to map the angle
    # to the stadium shape to prevent shear/skew between concentric rings.
    # Reference inner curb values:
    R_ref = 36.5
    semi_L_ref = 42.195
    L_ref = 84.39
    arc_len_ref = math.pi * R_ref
    P_ref = 2 * L_ref + 2 * arc_len_ref
    
    # Master zone fractions
    f1 = semi_L_ref / P_ref
    f2 = (semi_L_ref + arc_len_ref) / P_ref
    f3 = (3 * semi_L_ref + arc_len_ref) / P_ref
    f4 = (3 * semi_L_ref + 2 * arc_len_ref) / P_ref
    
    t = angle / (2 * math.pi)
    semi_L = ry - rx
    L = 2 * semi_L
    
    if t < f1:
        # East Straight (second half, going from y=0 to y=semi_L)
        x = rx
        y = (t / f1) * semi_L
    elif t < f2:
        # North Curve (semicircle centered at 0, semi_L)
        t_curve = (t - f1) / (f2 - f1)
        theta = t_curve * math.pi
        x = rx * math.cos(theta)
        y = semi_L + rx * math.sin(theta)
    elif t < f3:
        # West Straight (going down from y=semi_L to y=-semi_L)
        t_str = (t - f2) / (f3 - f2)
        x = -rx
        y = semi_L - t_str * L
    elif t < f4:
        # South Curve (semicircle centered at 0, -semi_L)
        t_curve = (t - f3) / (f4 - f3)
        theta = math.pi + t_curve * math.pi
        x = rx * math.cos(theta)
        y = -semi_L + rx * math.sin(theta)
    else:
        # East Straight (first half, going from y=-semi_L to y=0)
        t_str = (t - f4) / (1.0 - f4)
        x = rx
        y = -semi_L + t_str * semi_L
        
    return x, y

def create_material(name, color, roughness=0.5, metallic=0.0, alpha=1.0, emissive=0.0):
    mat = bpy.data.materials.get(name)
    if mat is not None:
        return mat
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    
    # Clear default nodes
    nodes.clear()
    
    # Create Principled BSDF and Output
    node_output = nodes.new(type='ShaderNodeOutputMaterial')
    principled = nodes.new(type='ShaderNodeBsdfPrincipled')
    links.new(principled.outputs['BSDF'], node_output.inputs['Surface'])
    
    principled.inputs['Base Color'].default_value = color
    principled.inputs['Roughness'].default_value = roughness
    principled.inputs['Metallic'].default_value = metallic
    
    if len(color) == 4 and color[3] < 1.0 or alpha < 1.0:
        principled.inputs['Alpha'].default_value = alpha if alpha < 1.0 else color[3]
        mat.blend_method = 'BLEND'
        
    if emissive > 0.0:
        if 'Emission Strength' in principled.inputs:
            principled.inputs['Emission Strength'].default_value = emissive
            principled.inputs['Emission Color'].default_value = color
        elif 'Emission' in principled.inputs:
            principled.inputs['Emission'].default_value = color[:3] + (1.0,)
            
    # Procedural PBR weathering, bumps, and grains based on material name
    if "Concrete" in name:
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 20.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.04
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
        mix = nodes.new(type='ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.blend_type = 'MIX'
        mix.inputs['Factor'].default_value = 0.15
        
        mix.inputs[6].default_value = color
        mix.inputs[7].default_value = (color[0]*0.7, color[1]*0.7, color[2]*0.7, color[3])
        links.new(noise.outputs['Color'], mix.inputs['Factor'])
        links.new(mix.outputs['Result'], principled.inputs['Base Color'])
        
    elif "Wood" in name:
        tex_coord = nodes.new(type='ShaderNodeTexCoord')
        mapping = nodes.new(type='ShaderNodeMapping')
        mapping.inputs['Scale'].default_value[0] = 25.0
        mapping.inputs['Scale'].default_value[1] = 1.0
        mapping.inputs['Scale'].default_value[2] = 1.0
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 8.0
        
        links.new(tex_coord.outputs['Generated'], mapping.inputs['Vector'])
        links.new(mapping.outputs['Vector'], noise.inputs['Vector'])
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (color[0]*0.75, color[1]*0.75, color[2]*0.75, color[3])
        color_ramp.color_ramp.elements[1].color = color
        
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.05
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    elif "Water" in name:
        wave1 = nodes.new(type='ShaderNodeTexWave')
        wave1.inputs['Scale'].default_value = 15.0
        wave2 = nodes.new(type='ShaderNodeTexNoise')
        wave2.inputs['Scale'].default_value = 10.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.08
        
        mix_wave = nodes.new(type='ShaderNodeMix')
        mix_wave.data_type = 'FLOAT'
        mix_wave.blend_type = 'MIX'
        mix_wave.inputs['Factor'].default_value = 0.5
        
        links.new(wave1.outputs['Color'], mix_wave.inputs[0])
        links.new(wave2.outputs['Fac'], mix_wave.inputs[1])
        links.new(mix_wave.outputs[0], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
        mat.blend_method = 'BLEND'
        principled.inputs['Alpha'].default_value = 0.55
        
    elif "Metal" in name or "Bronze" in name or "Gold" in name:
        tex_coord = nodes.new(type='ShaderNodeTexCoord')
        mapping = nodes.new(type='ShaderNodeMapping')
        mapping.inputs['Scale'].default_value[0] = 30.0
        mapping.inputs['Scale'].default_value[1] = 2.0
        mapping.inputs['Scale'].default_value[2] = 2.0
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 10.0
        
        links.new(tex_coord.outputs['Generated'], mapping.inputs['Vector'])
        links.new(mapping.outputs['Vector'], noise.inputs['Vector'])
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.02
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
        mix = nodes.new(type='ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.blend_type = 'MIX'
        mix.inputs['Factor'].default_value = 0.2
        mix.inputs[6].default_value = color
        mix.inputs[7].default_value = (color[0]*0.82, color[1]*0.82, color[2]*0.82, color[3])
        links.new(noise.outputs['Color'], mix.inputs['Factor'])
        links.new(mix.outputs['Result'], principled.inputs['Base Color'])
        
    elif "Marble" in name:
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 6.0
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (0.35, 0.35, 0.38, 1.0)
        color_ramp.color_ramp.elements[0].position = 0.4
        color_ramp.color_ramp.elements[1].color = color
        color_ramp.color_ramp.elements[1].position = 0.55
        
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
    elif "Blue" in name or "Tartan" in name:
        # Synthetic rubber track granule bump
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 80.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.012
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    elif "Infield_Grass" in name:
        # Manicured grass mowing stripes
        wave = nodes.new(type='ShaderNodeTexWave')
        wave.inputs['Scale'].default_value = 0.15
        wave.inputs['Distortion'].default_value = 0.0
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (0.08, 0.32, 0.1, 1.0)
        color_ramp.color_ramp.elements[1].color = (0.13, 0.42, 0.15, 1.0)
        
        links.new(wave.outputs['Color'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 40.0
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.015
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    return mat

def create_tier_concrete(name, rx_min, ry_min, rx_max, ry_max, z_min, z_max, num_rows, material, steps_per_ring=128):
    verts = []
    faces = []
    
    dr_x = (rx_max - rx_min) / num_rows
    dr_y = (ry_max - ry_min) / num_rows
    dz = (z_max - z_min) / num_rows
    
    for j in range(steps_per_ring):
        angle = 2 * math.pi * j / steps_per_ring
        for i in range(num_rows):
            r_x_A = rx_min + i * dr_x
            r_y_A = ry_min + i * dr_y
            z_A = z_min + i * dz
            
            r_x_B = rx_min + (i + 1) * dr_x
            r_y_B = ry_min + (i + 1) * dr_y
            z_B = z_A
            
            px_A, py_A = get_stadium_point(angle, r_x_A, r_y_A)
            px_B, py_B = get_stadium_point(angle, r_x_B, r_y_B)
            
            verts.append((px_A, py_A, z_A))
            verts.append((px_B, py_B, z_B))
            
    for j in range(steps_per_ring):
        next_j = (j + 1) % steps_per_ring
        offset = j * (2 * num_rows)
        next_offset = next_j * (2 * num_rows)
        
        for i in range(num_rows):
            v0 = offset + 2 * i
            v1 = offset + 2 * i + 1
            v2 = next_offset + 2 * i + 1
            v3 = next_offset + 2 * i
            faces.append((v0, v1, v2, v3))
            
            if i < num_rows - 1:
                v0_r = offset + 2 * i + 1
                v1_r = offset + 2 * (i + 1)
                v2_r = next_offset + 2 * (i + 1)
                v3_r = next_offset + 2 * i + 1
                faces.append((v0_r, v1_r, v2_r, v3_r))
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def carve_vomitories(bowl_obj, N, rx, ry, z_start, width, height, length):
    cutters = []
    if bpy.context.object and bpy.context.object.mode != 'OBJECT':
        bpy.ops.object.mode_set(mode='OBJECT')
        
    for j in range(N):
        angle = 2 * math.pi * (j + 0.5) / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        cx = rx * cos_a
        cy = ry * sin_a
        cz = z_start + height / 2
        
        bpy.ops.mesh.primitive_cube_add(size=1.0)
        cutter = bpy.context.active_object
        cutter.name = f"Cutter_{bowl_obj.name}_{j}"
        cutter.scale = (width, length, height)
        cutter.location = (cx, cy, cz)
        
        cutter.rotation_euler = (0, 0, angle + math.pi/2)
        cutters.append(cutter)
        
    bpy.ops.object.select_all(action='DESELECT')
    for c in cutters:
        c.select_set(True)
    bpy.context.view_layer.objects.active = cutters[0]
    bpy.ops.object.join()
    combined_cutter = bpy.context.active_object
    
    mod = bowl_obj.modifiers.new(name="Vomitories_Cut", type='BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.object = combined_cutter
    
    bpy.ops.object.select_all(action='DESELECT')
    bowl_obj.select_set(True)
    bpy.context.view_layer.objects.active = bowl_obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    
    bpy.ops.object.select_all(action='DESELECT')
    combined_cutter.select_set(True)
    bpy.ops.object.delete()

def generate_seats(tier_name, rx_min, ry_min, rx_max, ry_max, z_min, z_max, num_rows, seat_width=0.42, seat_spacing=0.55):
    seat_verts = { 'White': [], 'GreenLight': [], 'GreenDark': [], 'Red': [] }
    seat_faces = { 'White': [], 'GreenLight': [], 'GreenDark': [], 'Red': [] }
    seat_face_mats = { 'White': [], 'GreenLight': [], 'GreenDark': [], 'Red': [] }
    
    dr_x = (rx_max - rx_min) / num_rows
    dr_y = (ry_max - ry_min) / num_rows
    dz = (z_max - z_min) / num_rows
    
    W = 0.38
    D = 0.32
    H = 0.32
    T = 0.04
    
    template_verts = [
        (-W/2, 0, 0), (W/2, 0, 0),
        (-W/2, D, 0), (W/2, D, 0),
        (-W/2, D, T), (W/2, D, T),
        (-W/2, T, T), (W/2, T, T),
        (-W/2, T, H), (W/2, T, H),
        (-W/2, 0, H), (W/2, 0, H)
    ]
    
    template_faces = [
        (0, 1, 3, 2),
        (2, 3, 5, 4),
        (4, 5, 7, 6),
        (6, 7, 9, 8),
        (8, 9, 11, 10),
        (10, 11, 1, 0),
        (0, 2, 4, 6),
        (0, 6, 8, 10),
        (3, 1, 7, 5),
        (7, 1, 11, 9)
    ]
    
    N_aisles = 16
    aisle_angles = [2 * math.pi * k / N_aisles for k in range(N_aisles)]
    
    # Look up/create skin material
    mat_skin = bpy.data.materials.get("Stadium_Skin")
    if not mat_skin:
        mat_skin = create_material("Stadium_Skin", (0.92, 0.76, 0.65, 1.0), roughness=0.8)
        
    for row in range(num_rows):
        rx = rx_min + row * dr_x
        ry = ry_min + row * dr_y
        z = z_min + row * dz
        
        circumference = math.pi * (3 * (rx + ry) - math.sqrt((3 * rx + ry) * (rx + 3 * ry)))
        num_seats = int(circumference / seat_spacing)
        
        if "Lower" in tier_name:
            colors = ["GreenDark", "Red", "GreenLight", "White"]
            weights = [0.45, 0.35, 0.15, 0.05]
        elif "Middle" in tier_name:
            colors = ["GreenLight", "White", "GreenDark", "Red"]
            weights = [0.40, 0.30, 0.20, 0.10]
        else:
            colors = ["White", "GreenLight", "GreenDark", "Red"]
            weights = [0.60, 0.30, 0.05, 0.05]
            
        for s in range(num_seats):
            angle = 2 * math.pi * s / num_seats
            
            is_aisle = False
            for a_ang in aisle_angles:
                diff = abs(angle - a_ang)
                if diff > math.pi:
                    diff = 2 * math.pi - diff
                if diff < (1.2 / rx):
                    is_aisle = True
                    break
            if is_aisle:
                continue
                
            r_seat_x = rx + 0.35 * dr_x
            r_seat_y = ry + 0.35 * dr_y
            
            s_x, s_y = get_stadium_point(angle, r_seat_x, r_seat_y)
            s_z = z
            
            # Approximate tangent to orient the seat
            p1_x, p1_y = get_stadium_point(angle - 0.005, r_seat_x, r_seat_y)
            p2_x, p2_y = get_stadium_point(angle + 0.005, r_seat_x, r_seat_y)
            rot_z = math.atan2(p2_y - p1_y, p2_x - p1_x)
            c_r = math.cos(rot_z)
            s_r = math.sin(rot_z)
            
            col = random.choices(colors, weights=weights)[0]
            v_offset = len(seat_verts[col])
            
            # Add seat template geometry
            for tv in template_verts:
                rx_val = tv[0] * c_r - tv[1] * s_r
                ry_val = tv[0] * s_r + tv[1] * c_r
                rz_val = tv[2]
                seat_verts[col].append((s_x + rx_val, s_y + ry_val, s_z + rz_val))
                
            for tf in template_faces:
                seat_faces[col].append((tf[0] + v_offset, tf[1] + v_offset, tf[2] + v_offset, tf[3] + v_offset))
                seat_face_mats[col].append(0) # Seat material
                
            # 65% chance to place a spectator sitting on the seat
            # We seed the random with seat coordinates for determinism
            random.seed(int((s_x + 200.0) * 100 + (s_y + 200.0) * 10))
            if random.random() < 0.65:
                # 1. Torso (Clothing)
                v_torso = len(seat_verts[col])
                tx, ty, tz = 0.0, D/2, T + 0.16
                lx, ly, lz = 0.28, 0.24, 0.32
                for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                    rx_val = (tx + dx) * c_r - (ty + dy) * s_r
                    ry_val = (tx + dx) * s_r + (ty + dy) * c_r
                    seat_verts[col].append((s_x + rx_val, s_y + ry_val, s_z + tz + dz))
                for tf in [
                    (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 3, 2, 1), (4, 5, 6, 7)
                ]:
                    seat_faces[col].append((tf[0] + v_torso, tf[1] + v_torso, tf[2] + v_torso, tf[3] + v_torso))
                    seat_face_mats[col].append(0) 
                    
                # 2. Head (Skin tone)
                v_head = len(seat_verts[col])
                hx, hy, hz = 0.0, D/2, T + 0.42
                hlx, hly, hlz = 0.12, 0.12, 0.12
                for dx, dy, dz in [(-hlx/2, -hly/2, -hlz/2), (hlx/2, -hly/2, -hlz/2), (hlx/2, hly/2, -hlz/2), (-hlx/2, hly/2, -hlz/2),
                                   (-hlx/2, -hly/2, hlz/2), (hlx/2, -hly/2, hlz/2), (hlx/2, hly/2, hlz/2), (-hlx/2, hly/2, hlz/2)]:
                    rx_val = (hx + dx) * c_r - (hy + dy) * s_r
                    ry_val = (hx + dx) * s_r + (hy + dy) * c_r
                    seat_verts[col].append((s_x + rx_val, s_y + ry_val, s_z + hz + dz))
                for tf in [
                    (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 3, 2, 1), (4, 5, 6, 7)
                ]:
                    seat_faces[col].append((tf[0] + v_head, tf[1] + v_head, tf[2] + v_head, tf[3] + v_head))
                    seat_face_mats[col].append(1) 
                    
    created_objs = []
    for col in ['White', 'GreenLight', 'GreenDark', 'Red']:
        if len(seat_verts[col]) > 0:
            mesh = bpy.data.meshes.new(f"{tier_name}_Seats_{col}_Mesh")
            obj = bpy.data.objects.new(f"{tier_name}_Seats_{col}", mesh)
            bpy.context.collection.objects.link(obj)
            
            mesh.from_pydata(seat_verts[col], [], seat_faces[col])
            mesh.update()
            
            mat = bpy.data.materials.get(f"Stadium_Seat_{col}")
            if mat:
                obj.data.materials.append(mat)
            else:
                obj.data.materials.append(mat_skin)
                
            obj.data.materials.append(mat_skin)
            
            for f_idx, mat_idx in enumerate(seat_face_mats[col]):
                mesh.polygons[f_idx].material_index = mat_idx
                
            created_objs.append(obj)
            
    return created_objs

def create_walkway(name, rx, ry, z, width, thickness, material, steps=128):
    verts = []
    faces = []
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx - width/2, ry - width/2)
        px_out, py_out = get_stadium_point(angle, rx + width/2, ry + width/2)
        
        verts.append((px_in, py_in, z))
        verts.append((px_out, py_out, z))
        verts.append((px_in, py_in, z + thickness))
        verts.append((px_out, py_out, z + thickness))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 4
        next_offset = next_j * 4
        
        faces.append((offset + 1, next_offset + 1, next_offset + 3, offset + 3))
        faces.append((offset + 0, offset + 2, next_offset + 2, next_offset + 0))
        faces.append((offset + 2, next_offset + 2, next_offset + 3, offset + 3))
        faces.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_roof_canopy(name, rx_in, ry_in, z_in, rx_out, ry_out, z_out, thickness, material, steps=128):
    verts = []
    faces = []
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx_in, ry_in)
        px_out, py_out = get_stadium_point(angle, rx_out, ry_out)
        
        # Bottom face
        verts.append((px_in, py_in, z_in))
        verts.append((px_out, py_out, z_out))
        # Top face
        verts.append((px_in, py_in, z_in + thickness))
        verts.append((px_out, py_out, z_out + thickness))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 4
        next_offset = next_j * 4
        
        # Outer rim
        faces.append((offset + 1, next_offset + 1, next_offset + 3, offset + 3))
        # Inner rim
        faces.append((offset + 0, offset + 2, next_offset + 2, next_offset + 0))
        # Top face
        faces.append((offset + 2, next_offset + 2, next_offset + 3, offset + 3))
        # Bottom face
        faces.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_columns(name, N, rx, ry, h_start, h_end, width, depth, material):
    verts = []
    faces = []
    
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        c_x = rx * cos_a
        c_y = ry * sin_a
        
        rot_z = angle
        c_r = math.cos(rot_z)
        s_r = math.sin(rot_z)
        
        v_offset = len(verts)
        
        rx_top = rx + 1.5
        ry_top = ry + 1.5
        c_x_top = rx_top * cos_a
        c_y_top = ry_top * sin_a
        
        b_verts = [
            (-width/2, -depth/2, h_start),
            ( width/2, -depth/2, h_start),
            ( width/2,  depth/2, h_start),
            (-width/2,  depth/2, h_start)
        ]
        t_verts = [
            (-width/2, -depth/2, h_end),
            ( width/2, -depth/2, h_end),
            ( width/2,  depth/2, h_end),
            (-width/2,  depth/2, h_end)
        ]
        
        for v in b_verts:
            rx_val = v[0] * c_r - v[1] * s_r
            ry_val = v[0] * s_r + v[1] * c_r
            verts.append((c_x + rx_val, c_y + ry_val, v[2]))
            
        for v in t_verts:
            rx_val = v[0] * c_r - v[1] * s_r
            ry_val = v[0] * s_r + v[1] * c_r
            verts.append((c_x_top + rx_val, c_y_top + ry_val, v[2]))
            
        faces.append((v_offset + 0, v_offset + 1, v_offset + 2, v_offset + 3))
        faces.append((v_offset + 4, v_offset + 7, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 0, v_offset + 4, v_offset + 5, v_offset + 1))
        faces.append((v_offset + 1, v_offset + 5, v_offset + 6, v_offset + 2))
        faces.append((v_offset + 2, v_offset + 6, v_offset + 7, v_offset + 3))
        faces.append((v_offset + 3, v_offset + 7, v_offset + 4, v_offset + 0))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_louvers(name, rx, ry, z, height, slat_w=0.08, slat_d=0.04, spacing=0.4, material=None):
    verts = []
    faces = []
    
    circumference = math.pi * (3 * (rx + ry) - math.sqrt((3 * rx + ry) * (rx + 3 * ry)))
    N = int(circumference / spacing)
    
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        c_x = rx * cos_a
        c_y = ry * sin_a
        
        rot_z = angle
        c_r = math.cos(rot_z)
        s_r = math.sin(rot_z)
        
        v_offset = len(verts)
        
        b_verts = [
            (-slat_w/2, -slat_d/2, z),
            ( slat_w/2, -slat_d/2, z),
            ( slat_w/2,  slat_d/2, z),
            (-slat_w/2,  slat_d/2, z)
        ]
        t_verts = [
            (-slat_w/2, -slat_d/2, z + height),
            ( slat_w/2, -slat_d/2, z + height),
            ( slat_w/2,  slat_d/2, z + height),
            (-slat_w/2,  slat_d/2, z + height)
        ]
        
        for v in b_verts:
            rx_val = v[0] * c_r - v[1] * s_r
            ry_val = v[0] * s_r + v[1] * c_r
            verts.append((c_x + rx_val, c_y + ry_val, v[2]))
            
        for v in t_verts:
            rx_val = v[0] * c_r - v[1] * s_r
            ry_val = v[0] * s_r + v[1] * c_r
            verts.append((c_x + rx_val, c_y + ry_val, v[2]))
            
        faces.append((v_offset + 0, v_offset + 1, v_offset + 2, v_offset + 3))
        faces.append((v_offset + 4, v_offset + 7, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 0, v_offset + 4, v_offset + 5, v_offset + 1))
        faces.append((v_offset + 1, v_offset + 5, v_offset + 6, v_offset + 2))
        faces.append((v_offset + 2, v_offset + 6, v_offset + 7, v_offset + 3))
        faces.append((v_offset + 3, v_offset + 7, v_offset + 4, v_offset + 0))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_roof_trusses(name, N, rx_out, ry_out, z_out, rx_in, ry_in, z_in, truss_w=0.25, truss_depth=1.2, material=None):
    verts = []
    faces = []
    
    def add_beam(p1, p2, w, d, local_verts, local_faces):
        dy = p2[0] - p1[0]
        dz = p2[1] - p1[1]
        length = math.sqrt(dy*dy + dz*dz)
        if length < 1e-4:
            return
        
        uy = dy / length
        uz = dz / length
        ny = -uz
        nz = uy
        
        v_offset = len(local_verts)
        local_verts.append((-w/2, p1[0] - d/2*ny, p1[1] - d/2*nz))
        local_verts.append(( w/2, p1[0] - d/2*ny, p1[1] - d/2*nz))
        local_verts.append(( w/2, p1[0] + d/2*ny, p1[1] + d/2*nz))
        local_verts.append((-w/2, p1[0] + d/2*ny, p1[1] + d/2*nz))
        
        local_verts.append((-w/2, p2[0] - d/2*ny, p2[1] - d/2*nz))
        local_verts.append(( w/2, p2[0] - d/2*ny, p2[1] - d/2*nz))
        local_verts.append(( w/2, p2[0] + d/2*ny, p2[1] + d/2*nz))
        local_verts.append((-w/2, p2[0] + d/2*ny, p2[1] + d/2*nz))
        
        local_faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        local_faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        local_faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        local_faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        local_faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        local_faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))

    for j in range(N):
        angle = 2 * math.pi * j / N
        px_out, py_out = get_stadium_point(angle, rx_out, ry_out)
        px_in, py_in = get_stadium_point(angle, rx_in, ry_in)
        r_out = math.hypot(px_out, py_out)
        r_in = math.hypot(px_in, py_in)
        cos_a = px_out / r_out if r_out > 0 else 1.0
        sin_a = py_out / r_out if r_out > 0 else 0.0
        
        local_verts = []
        local_faces = []
        
        p_top_out = (r_out, z_out)
        p_top_in = (r_in, z_in)
        add_beam(p_top_out, p_top_in, truss_w, 0.15, local_verts, local_faces)
        
        p_bot_out = (r_out, z_out - truss_depth)
        p_bot_in = (r_in, z_in - truss_depth * 0.4)
        add_beam(p_bot_out, p_bot_in, truss_w, 0.15, local_verts, local_faces)
        
        num_divs = 6
        for d_i in range(num_divs):
            t = d_i / num_divs
            next_t = (d_i + 1) / num_divs
            
            p_top_curr = (r_out + t * (r_in - r_out), z_out + t * (z_in - z_out))
            p_top_next = (r_out + next_t * (r_in - r_out), z_out + next_t * (z_in - z_out))
            
            p_bot_curr = (r_out + t * (r_in - r_out), (z_out - truss_depth) + t * ((z_in - truss_depth*0.4) - (z_out - truss_depth)))
            p_bot_next = (r_out + next_t * (r_in - r_out), (z_out - truss_depth) + next_t * ((z_in - truss_depth*0.4) - (z_out - truss_depth)))
            
            if d_i % 2 == 0:
                add_beam(p_top_curr, p_bot_next, truss_w * 0.7, 0.08, local_verts, local_faces)
            else:
                add_beam(p_bot_curr, p_top_next, truss_w * 0.7, 0.08, local_verts, local_faces)
                
            if d_i > 0:
                add_beam(p_top_curr, p_bot_curr, truss_w * 0.7, 0.08, local_verts, local_faces)
                
        v_offset_glob = len(verts)
        for lv in local_verts:
            x_g = lv[1] * cos_a - lv[0] * sin_a
            y_g = lv[1] * sin_a + lv[0] * cos_a
            z_g = lv[2]
            verts.append((x_g, y_g, z_g))
            
        for lf in local_faces:
            faces.append((lf[0] + v_offset_glob, lf[1] + v_offset_glob, lf[2] + v_offset_glob, lf[3] + v_offset_glob))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_purlins(name, N_segments, rx_list, ry_list, z_start, z_end, width, height, material):
    verts = []
    faces = []
    
    for r_i in range(len(rx_list)):
        rx = rx_list[r_i]
        ry = ry_list[r_i]
        z = z_start + r_i * (z_end - z_start) / len(rx_list)
        
        r_offset = len(verts)
        for j in range(N_segments):
            angle = 2 * math.pi * j / N_segments
            c_x, c_y = get_stadium_point(angle, rx, ry)
            
            p1_x, p1_y = get_stadium_point(angle - 0.005, rx, ry)
            p2_x, p2_y = get_stadium_point(angle + 0.005, rx, ry)
            tx_raw = p2_x - p1_x
            ty_raw = p2_y - p1_y
            t_len = math.hypot(tx_raw, ty_raw)
            tx = tx_raw / t_len if t_len > 0 else 0.0
            ty = ty_raw / t_len if t_len > 0 else 1.0
            nx = ty
            ny = -tx
            
            verts.append((c_x - width/2*nx, c_y - width/2*ny, z - height/2))
            verts.append((c_x + width/2*nx, c_y + width/2*ny, z - height/2))
            verts.append((c_x + width/2*nx, c_y + width/2*ny, z + height/2))
            verts.append((c_x - width/2*nx, c_y - width/2*ny, z + height/2))
            
        for j in range(N_segments):
            next_j = (j + 1) % N_segments
            offset = r_offset + j * 4
            next_offset = r_offset + next_j * 4
            
            faces.append((offset + 0, offset + 1, next_offset + 1, next_offset + 0))
            faces.append((offset + 1, offset + 2, next_offset + 2, next_offset + 1))
            faces.append((offset + 2, offset + 3, next_offset + 3, next_offset + 2))
            faces.append((offset + 3, offset + 0, next_offset + 0, next_offset + 3))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_flags(name, N, rx, ry, z, height, width, flag_materials):
    verts = []
    faces = []
    face_mats = []
    
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        c_x = rx * cos_a
        c_y = ry * sin_a
        
        tx = -sin_a
        ty = cos_a
        
        v_offset = len(verts)
        
        verts.append((c_x - width/2*tx, c_y - width/2*ty, z - height))
        verts.append((c_x + width/2*tx, c_y + width/2*ty, z - height))
        verts.append((c_x + width/2*tx, c_y + width/2*ty, z))
        verts.append((c_x - width/2*tx, c_y - width/2*ty, z))
        
        faces.append((v_offset + 0, v_offset + 1, v_offset + 2, v_offset + 3))
        
        mat_idx = j % len(flag_materials)
        face_mats.append(mat_idx)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    for mat in flag_materials:
        obj.data.materials.append(mat)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_floodlights(name, N, rx, ry, z, scale=0.3):
    verts = []
    faces = []
    
    sides = 8
    cyl_verts = []
    cyl_faces = []
    
    r_light = 0.2
    length = 0.5
    
    for s in range(sides):
        ang = 2 * math.pi * s / sides
        cos_s = math.cos(ang)
        sin_s = math.sin(ang)
        
        cyl_verts.append((r_light * cos_s, r_light * sin_s, 0.0))
        cyl_verts.append((r_light * cos_s, r_light * sin_s, length))
        
    for s in range(sides):
        ns = (s + 1) % sides
        cyl_faces.append((2*s, 2*ns, 2*ns+1, 2*s+1))
    
    cyl_faces.append(tuple(2*s+1 for s in range(sides)))
    cyl_faces.append(tuple(2*(sides-1-s) for s in range(sides)))
    
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        c_x = rx * cos_a
        c_y = ry * sin_a
        
        dir_x = -cos_a
        dir_y = -sin_a
        dir_z = -0.6
        len_dir = math.sqrt(dir_x**2 + dir_y**2 + dir_z**2)
        dir_x /= len_dir
        dir_y /= len_dir
        dir_z /= len_dir
        
        up_x, up_y, up_z = 0.0, 0.0, 1.0
        rx_c = up_y * dir_z - up_z * dir_y
        ry_c = up_z * dir_x - up_x * dir_z
        rz_c = up_x * dir_y - up_y * dir_x
        len_r = math.sqrt(rx_c**2 + ry_c**2 + rz_c**2)
        rx_c /= len_r
        ry_c /= len_r
        rz_c /= len_r
        
        ux = dir_y * rz_c - dir_z * ry_c
        uy = dir_z * rx_c - dir_x * rz_c
        uz = dir_x * ry_c - dir_y * rz_c
        
        v_offset = len(verts)
        
        for cv in cyl_verts:
            x_rot = cv[0] * rx_c + cv[1] * ux + cv[2] * dir_x
            y_rot = cv[0] * ry_c + cv[1] * uy + cv[2] * dir_y
            z_rot = cv[0] * rz_c + cv[1] * uz + cv[2] * dir_z
            
            verts.append((c_x + x_rot, c_y + y_rot, z + z_rot))
            
        for cf in cyl_faces:
            faces.append(tuple(v + v_offset for v in cf))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    mat_metal = bpy.data.materials.get("Stadium_Metal")
    mat_light = bpy.data.materials.get("Stadium_Light")
    
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_light)
    
    for j in range(N):
        base_f = j * (sides + 2)
        for f_offset in range(sides + 1):
            mesh.polygons[base_f + f_offset].material_index = 0
        mesh.polygons[base_f + sides + 1].material_index = 1
        
    return obj

def create_vip_boxes(name, rx_in, ry_in, rx_out, ry_out, z_floor, z_ceil, N_suites=24, material_concrete=None, material_glass=None, material_metal=None):
    verts = []
    faces = []
    face_mats = []
    
    steps = 128
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx_in, ry_in)
        px_out, py_out = get_stadium_point(angle, rx_out, ry_out)
        
        verts.append((px_in, py_in, z_floor))
        verts.append((px_out, py_out, z_floor))
        verts.append((px_in, py_in, z_ceil))
        verts.append((px_out, py_out, z_ceil))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 4
        next_offset = next_j * 4
        
        faces.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        face_mats.append(0)
        faces.append((offset + 2, offset + 3, next_offset + 3, next_offset + 2))
        face_mats.append(0)
        faces.append((offset + 1, next_offset + 1, next_offset + 3, offset + 3))
        face_mats.append(0)
        faces.append((offset + 0, offset + 2, next_offset + 2, next_offset + 0))
        face_mats.append(1)
        
    div_step = steps // N_suites
    for s in range(N_suites):
        j = s * div_step
        offset = j * 4
        
        faces.append((offset + 0, offset + 1, offset + 3, offset + 2))
        face_mats.append(0)
        
        angle_mid = 2 * math.pi * (j + div_step/2) / steps
        c_x, c_y = get_stadium_point(angle_mid, rx_in + 0.8, ry_in + 0.8)
        
        p1_x, p1_y = get_stadium_point(angle_mid - 0.005, rx_in, ry_in)
        p2_x, p2_y = get_stadium_point(angle_mid + 0.005, rx_in, ry_in)
        tx_raw = p2_x - p1_x
        ty_raw = p2_y - p1_y
        t_len = math.hypot(tx_raw, ty_raw)
        tx = tx_raw / t_len if t_len > 0 else 0.0
        ty = ty_raw / t_len if t_len > 0 else 1.0
        nx = ty
        ny = -tx
        
        c_z = z_floor + 0.85
        
        tw = 2.0
        td = 0.5
        th = 0.04
        
        v_tab = len(verts)
        for dx, dy, dz in [(-tw/2, -td/2, 0), (tw/2, -td/2, 0), (tw/2, td/2, 0), (-tw/2, td/2, 0),
                           (-tw/2, -td/2, -th), (tw/2, -td/2, -th), (tw/2, td/2, -th), (-tw/2, td/2, -th)]:
            verts.append((c_x + dx * tx + dy * nx, c_y + dx * ty + dy * ny, c_z + dz))
            
        faces.append((v_tab + 0, v_tab + 1, v_tab + 2, v_tab + 3))
        faces.append((v_tab + 4, v_tab + 7, v_tab + 6, v_tab + 5))
        faces.append((v_tab + 0, v_tab + 4, v_tab + 5, v_tab + 1))
        faces.append((v_tab + 1, v_tab + 5, v_tab + 6, v_tab + 2))
        faces.append((v_tab + 2, v_tab + 6, v_tab + 7, v_tab + 3))
        faces.append((v_tab + 3, v_tab + 7, v_tab + 4, v_tab + 0))
        for _ in range(6): face_mats.append(2)
        
        # Sofa Seat
        v_sofa = len(verts)
        sw, sd, sh = 1.6, 0.4, 0.4
        c_x_sofa, c_y_sofa = get_stadium_point(angle_mid, rx_in + 1.25, ry_in + 1.25)
        for dx, dy, dz in [(-sw/2, -sd/2, 0), (sw/2, -sd/2, 0), (sw/2, sd/2, 0), (-sw/2, sd/2, 0),
                           (-sw/2, -sd/2, sh), (sw/2, -sd/2, sh), (sw/2, sd/2, sh), (-sw/2, sd/2, sh)]:
            verts.append((c_x_sofa + dx * tx + dy * nx, c_y_sofa + dx * ty + dy * ny, z_floor + dz))
        faces.append((v_sofa + 0, v_sofa + 1, v_sofa + 2, v_sofa + 3))
        faces.append((v_sofa + 4, v_sofa + 7, v_sofa + 6, v_sofa + 5))
        faces.append((v_sofa + 0, v_sofa + 4, v_sofa + 5, v_sofa + 1))
        faces.append((v_sofa + 1, v_sofa + 5, v_sofa + 6, v_sofa + 2))
        faces.append((v_sofa + 2, v_sofa + 6, v_sofa + 7, v_sofa + 3))
        faces.append((v_sofa + 3, v_sofa + 7, v_sofa + 4, v_sofa + 0))
        for _ in range(6): face_mats.append(2)
        
        # Sofa Backrest
        v_back = len(verts)
        bw, bd, bh = 1.6, 0.08, 0.4
        c_x_back, c_y_back = get_stadium_point(angle_mid, rx_in + 1.42, ry_in + 1.42)
        for dx, dy, dz in [(-bw/2, -bd/2, 0.4), (bw/2, -bd/2, 0.4), (bw/2, bd/2, 0.4), (-bw/2, bd/2, 0.4),
                           (-bw/2, -bd/2, 0.4+bh), (bw/2, -bd/2, 0.4+bh), (bw/2, bd/2, 0.4+bh), (-bw/2, bd/2, 0.4+bh)]:
            verts.append((c_x_back + dx * tx + dy * nx, c_y_back + dx * ty + dy * ny, z_floor + dz))
        faces.append((v_back + 0, v_back + 1, v_back + 2, v_back + 3))
        faces.append((v_back + 4, v_back + 7, v_back + 6, v_back + 5))
        faces.append((v_back + 0, v_back + 4, v_back + 5, v_back + 1))
        faces.append((v_back + 1, v_back + 5, v_back + 6, v_back + 2))
        faces.append((v_back + 2, v_back + 6, v_back + 7, v_back + 3))
        faces.append((v_back + 3, v_back + 7, v_back + 4, v_back + 0))
        for _ in range(6): face_mats.append(2)
        
        # TV Screen on back wall (emissive screen)
        v_tv = len(verts)
        vw, vd, vh = 1.0, 0.02, 0.6
        c_x_tv, c_y_tv = get_stadium_point(angle_mid, rx_in + 1.52, ry_in + 1.52)
        for dx, dy, dz in [(-vw/2, -vd/2, 1.0), (vw/2, -vd/2, 1.0), (vw/2, vd/2, 1.0), (-vw/2, vd/2, 1.0),
                           (-vw/2, -vd/2, 1.0+vh), (vw/2, -vd/2, 1.0+vh), (vw/2, vd/2, 1.0+vh), (-vw/2, vd/2, 1.0+vh)]:
            verts.append((c_x_tv + dx * tx + dy * nx, c_y_tv + dx * ty + dy * ny, z_floor + dz))
        faces.append((v_tv + 0, v_tv + 1, v_tv + 2, v_tv + 3))
        faces.append((v_tv + 4, v_tv + 7, v_tv + 6, v_tv + 5))
        faces.append((v_tv + 0, v_tv + 4, v_tv + 5, v_tv + 1))
        faces.append((v_tv + 1, v_tv + 5, v_tv + 6, v_tv + 2))
        faces.append((v_tv + 2, v_tv + 6, v_tv + 7, v_tv + 3))
        faces.append((v_tv + 3, v_tv + 7, v_tv + 4, v_tv + 0))
        for _ in range(5): face_mats.append(2) # metal frame
        face_mats.append(3) # emissive screen
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_metal)
    
    # Append emissive light material for TV screen
    mat_light = bpy.data.materials.get("Stadium_Light")
    if mat_light:
        obj.data.materials.append(mat_light)
    else:
        obj.data.materials.append(material_metal) # index 3 fallback
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_jumbotrons(name, y_pos, z_pos, width, height, thickness, material_frame, material_screen, material_blue=None, material_orange=None, material_white=None):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    for sign in [1, -1]:
        v_offset = len(verts)
        y = y_pos * sign
        w = width
        t = thickness
        h = height
        
        b_verts = [
            (-w/2, -t/2, -h/2), ( w/2, -t/2, -h/2), ( w/2,  t/2, -h/2), (-w/2,  t/2, -h/2),
            (-w/2, -t/2,  h/2), ( w/2, -t/2,  h/2), ( w/2,  t/2,  h/2), (-w/2,  t/2,  h/2)
        ]
        
        for v in b_verts:
            if sign == 1:
                verts.append((v[0], y + v[1], z_pos + v[2]))
            else:
                verts.append((-v[0], y - v[1], z_pos + v[2]))
                
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
        for _ in range(6): face_mats.append(0) # frame
        
        v_screen = len(verts)
        sw = w - 0.4
        sh = h - 0.4
        st = -t/2 - 0.01
        
        verts.append((-sw/2, st, -sh/2))
        verts.append(( sw/2, st, -sh/2))
        verts.append(( sw/2, st,  sh/2))
        verts.append((-sw/2, st,  sh/2))
        
        for i in range(4):
            v = verts[v_screen + i]
            if sign == 1:
                verts[v_screen + i] = (v[0], y + v[1], z_pos + v[2])
            else:
                verts[v_screen + i] = (-v[0], y - v[1], z_pos + v[2])
                
        faces.append((v_screen + 0, v_screen + 1, v_screen + 2, v_screen + 3))
        face_mats.append(1) # screen
        
        # Vertical support hangers from the top of the jumbotron to the roof canopy
        top_z = z_pos + h/2
        roof_z = 29.12
        for offset_x in [-w/2 + 2.0, w/2 - 2.0]:
            for offset_y in [-t/3, t/3]:
                p_start = (offset_x, (y_pos + offset_y) * sign, top_z)
                p_end = (offset_x, (y_pos + offset_y) * sign, roof_z)
                add_cylinder_between_points(verts, faces, face_mats, 0, p_start, p_end, 0.12, steps=4)
                
        # Interactive scoreboard content layout on the screen:
        screen_y = y + st * sign
        
        # 1. Dark Blue Header panel
        add_box_local(0.0, screen_y - 0.02 * sign, z_pos + h/2 - 0.8, sw, 0.02, 0.8, 2)
        # 2. White horizontal lane line dividers
        for k in range(5):
            y_line_z = z_pos + h/2 - 1.8 - k * 1.3
            add_box_local(0.0, screen_y - 0.02 * sign, y_line_z, sw - 0.8, 0.02, 0.04, 4)
            
        # 3. Add scoreboard digital numbers at top right (e.g. "9.83s")
        add_vertical_digit(verts, faces, face_mats, (sw/2 - 2.8) * sign, screen_y, z_pos + h/2 - 0.8, '9', sign, 3, scale=0.8)
        # draw a dot
        add_box_local((sw/2 - 2.1) * sign, screen_y - 0.02 * sign, z_pos + h/2 - 1.1, 0.04, 0.02, 0.04, 3)
        add_vertical_digit(verts, faces, face_mats, (sw/2 - 1.8) * sign, screen_y, z_pos + h/2 - 0.8, '8', sign, 3, scale=0.8)
        add_vertical_digit(verts, faces, face_mats, (sw/2 - 0.8) * sign, screen_y, z_pos + h/2 - 0.8, '3', sign, 3, scale=0.8)
        
        # 4. Colorful rank/lane boxes
        # Rank 1: Lane 4 (yellow box)
        add_box_local(- (sw/2 - 1.2) * sign, screen_y - 0.02 * sign, z_pos + h/2 - 2.45, 0.4, 0.02, 0.4, 3)
        # Rank 2: Lane 3 (blue box)
        add_box_local(- (sw/2 - 1.2) * sign, screen_y - 0.02 * sign, z_pos + h/2 - 3.75, 0.4, 0.02, 0.4, 2)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_frame)  # 0
    obj.data.materials.append(material_screen) # 1
    
    # Optional detailing materials
    for m in [material_blue, material_orange, material_white]:
        if m: obj.data.materials.append(m)
        else: obj.data.materials.append(material_screen)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_led_ribbon(name, rx, ry, z, height, material_light, material_dark, steps=128):
    verts = []
    faces = []
    face_mats = []
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx, ry)
        
        verts.append((px, py, z))
        verts.append((px, py, z + height))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 2
        next_offset = next_j * 2
        
        faces.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        
        # Alternating pattern: 4 panels light, 2 panels dark to simulate chevrons/moving dots
        if (j // 2) % 3 == 0:
            face_mats.append(1) # dark metal
        else:
            face_mats.append(0) # light
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_dark)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_catwalks_and_speakers(name, rx, ry, z, material_metal, material_speaker):
    verts = []
    faces = []
    face_mats = []
    
    steps = 96
    width = 0.8
    thick = 0.05
    rail_h = 1.0
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        cx = rx * cos_a
        cy = ry * sin_a
        nx = cos_a
        ny = sin_a
        
        verts.append((cx - width/2*nx, cy - width/2*ny, z))
        verts.append((cx + width/2*nx, cy + width/2*ny, z))
        verts.append((cx - width/2*nx, cy - width/2*ny, z + rail_h))
        verts.append((cx + width/2*nx, cy + width/2*ny, z + rail_h))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 4
        next_offset = next_j * 4
        
        faces.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        face_mats.append(0)
        faces.append((offset + 0, offset + 2, next_offset + 2, next_offset + 0))
        face_mats.append(0)
        faces.append((offset + 1, next_offset + 1, next_offset + 3, offset + 3))
        face_mats.append(0)
        
    N_speakers = 24
    for s in range(N_speakers):
        angle = 2 * math.pi * s / N_speakers
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        cx = (rx - 1.0) * cos_a
        cy = (ry - 1.0) * sin_a
        cz = z - 0.8
        
        tx = -sin_a
        ty = cos_a
        nx = cos_a
        ny = sin_a
        
        sw = 0.5
        sd = 0.6
        sh = 0.8
        
        v_sp = len(verts)
        tilt = math.radians(25)
        c_t = math.cos(tilt)
        s_t = math.sin(tilt)
        
        for dx, dy, dz in [(-sw/2, -sd/2, -sh/2), (sw/2, -sd/2, -sh/2), (sw/2, sd/2, -sh/2), (-sw/2, sd/2, -sh/2),
                           (-sw/2, -sd/2, sh/2), (sw/2, -sd/2, sh/2), (sw/2, sd/2, sh/2), (-sw/2, sd/2, sh/2)]:
            dy_rot = dy * c_t - dz * s_t
            dz_rot = dy * s_t + dz * c_t
            
            gx = cx + dx * tx + dy_rot * nx
            gy = cy + dx * ty + dy_rot * ny
            gz = cz + dz_rot
            verts.append((gx, gy, gz))
            
        faces.append((v_sp + 0, v_sp + 1, v_sp + 2, v_sp + 3))
        faces.append((v_sp + 4, v_sp + 7, v_sp + 6, v_sp + 5))
        faces.append((v_sp + 0, v_sp + 4, v_sp + 5, v_sp + 1))
        faces.append((v_sp + 1, v_sp + 5, v_sp + 6, v_sp + 2))
        faces.append((v_sp + 2, v_sp + 6, v_sp + 7, v_sp + 3))
        faces.append((v_sp + 3, v_sp + 7, v_sp + 4, v_sp + 0))
        for _ in range(6): face_mats.append(1)
        
    # 4 Hanging Subwoofer Speaker Arrays (Phase 5)
    for angle in [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]:
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        # Base coordinate under catwalk
        cx = (rx - 2.5) * cos_a
        cy = (ry - 2.5) * sin_a
        
        # Draw 2 hanging steel chains from catwalk to the first box
        for chain_offset in [-0.3, 0.3]:
            # Chains go from z down to z - 1.25
            add_cylinder_between_points(verts, faces, face_mats, 0,
                                         (cx + chain_offset * -sin_a, cy + chain_offset * cos_a, z),
                                         (cx + chain_offset * -sin_a, cy + chain_offset * cos_a, z - 1.25),
                                         0.02, steps=4)
                                         
        # Draw 3 stacked speaker cabinets (speaker material index 1, metal index 0)
        tx = -sin_a
        ty = cos_a
        nx = cos_a
        ny = sin_a
        
        sw_sub = 0.8
        sd_sub = 0.7
        sh_sub = 0.45
        
        for k_idx in range(3):
            cz_sub = z - 1.5 - k_idx * 0.52
            
            # Rotation of speaker cabinets: face inward toward infield
            sub_tilt = math.radians(15 + k_idx * 5)
            c_st = math.cos(sub_tilt)
            s_st = math.sin(sub_tilt)
            
            v_sub = len(verts)
            for dx, dy, dz in [(-sw_sub/2, -sd_sub/2, -sh_sub/2), (sw_sub/2, -sd_sub/2, -sh_sub/2),
                               (sw_sub/2, sd_sub/2, -sh_sub/2), (-sw_sub/2, sd_sub/2, -sh_sub/2),
                               (-sw_sub/2, -sd_sub/2, sh_sub/2), (sw_sub/2, -sd_sub/2, sh_sub/2),
                               (sw_sub/2, sd_sub/2, sh_sub/2), (-sw_sub/2, sd_sub/2, sh_sub/2)]:
                dy_rot = dy * c_st - dz * s_st
                dz_rot = dy * s_st + dz * c_st
                
                gx = cx + dx * tx + dy_rot * -nx
                gy = cy + dx * ty + dy_rot * -ny
                gz = cz_sub + dz_rot
                verts.append((gx, gy, gz))
                
            faces.append((v_sub + 0, v_sub + 1, v_sub + 2, v_sub + 3))
            faces.append((v_sub + 4, v_sub + 7, v_sub + 6, v_sub + 5))
            faces.append((v_sub + 0, v_sub + 4, v_sub + 5, v_sub + 1))
            faces.append((v_sub + 1, v_sub + 5, v_sub + 6, v_sub + 2))
            faces.append((v_sub + 2, v_sub + 6, v_sub + 7, v_sub + 3))
            faces.append((v_sub + 3, v_sub + 7, v_sub + 4, v_sub + 0))
            for _ in range(6): face_mats.append(1)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_speaker)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_spidercam(name, material_metal, material_light, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    # 1. 4 Suspension Cables (index 0 - metal)
    attachment_points = [
        (65.0, 95.0, 28.0),
        (-65.0, 95.0, 28.0),
        (-65.0, -95.0, 28.0),
        (65.0, -95.0, 28.0)
    ]
    cam_center = (0.0, 0.0, 18.0)
    
    for pt in attachment_points:
        add_cylinder_between_points(verts, faces, face_mats, 0, pt, cam_center, 0.015, steps=3)
        
    def add_box_local(cx, cy, cz, dlx, dly, dlz, mat_idx, rz=0.0):
        v_start = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-dlx/2, -dly/2, -dlz/2), (dlx/2, -dly/2, -dlz/2), (dlx/2, dly/2, -dlz/2), (-dlx/2, dly/2, -dlz/2),
                           (-dlx/2, -dly/2, dlz/2), (dlx/2, -dly/2, dlz/2), (dlx/2, dly/2, dlz/2), (-dlx/2, dly/2, dlz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((cx + rx, cy + ry, cz + dz))
        faces.append((v_start + 0, v_start + 1, v_start + 5, v_start + 4))
        faces.append((v_start + 1, v_start + 2, v_start + 6, v_start + 5))
        faces.append((v_start + 2, v_start + 3, v_start + 7, v_start + 6))
        faces.append((v_start + 3, v_start + 0, v_start + 4, v_start + 7))
        faces.append((v_start + 0, v_start + 3, v_start + 2, v_start + 1))
        faces.append((v_start + 4, v_start + 5, v_start + 6, v_start + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    # 2. Camera Pod Housing / Outer Frame
    add_box_local(0.0, 0.0, 18.0, 0.6, 0.6, 0.3, 0)
    add_box_local(0.0, 0.0, 18.0, 0.45, 0.45, 0.25, 2)
    
    # 3. Gimbal Yoke / Bracket
    add_box_local(-0.25, 0.0, 17.75, 0.06, 0.1, 0.30, 0)
    add_box_local(0.25, 0.0, 17.75, 0.06, 0.1, 0.30, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.25, 0.0, 17.65), (0.25, 0.0, 17.65), 0.04, steps=4)
    
    # 4. Camera Body & Lens
    add_box_local(0.0, 0.0, 17.65, 0.32, 0.28, 0.25, 0, rz=0.0)
    add_cylinder_between_points(verts, faces, face_mats, 0,
                                 (0.0, -0.1, 17.65),
                                 (0.0, -0.3, 17.65 - 0.1),
                                 0.08, steps=6)
    add_box_local(0.0, -0.31, 17.65 - 0.1, 0.04, 0.01, 0.04, 1)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_blue)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_greenery(name, rx, ry, z, thickness, height=0.5, count=120, material=None):
    verts = []
    faces = []
    
    for j in range(count):
        angle = 2 * math.pi * j / count + random.uniform(-0.02, 0.02)
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        cx = (rx + thickness/2 - 0.1) * cos_a
        cy = (ry + thickness/2 - 0.1) * sin_a
        cz = z + 0.1
        
        v_offset = len(verts)
        sz = random.uniform(0.3, 0.6)
        
        for k in range(3):
            ang_plane = k * math.pi / 3
            c_p = math.cos(ang_plane) * sz
            s_p = math.sin(ang_plane) * sz
            
            verts.append((cx - c_p, cy - s_p, cz))
            verts.append((cx + c_p, cy + s_p, cz))
            verts.append((cx + c_p, cy + s_p, cz + sz))
            verts.append((cx - c_p, cy - s_p, cz + sz))
            
            faces.append((v_offset + k*4 + 0, v_offset + k*4 + 1, v_offset + k*4 + 2, v_offset + k*4 + 3))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material:
        obj.data.materials.append(material)
        
    return obj

def create_trackside_equipment(material_blue, material_metal, material_net, hj_x=0.0, hj_y=52.0, cage_x=0.0, cage_y=-55.0):
    verts = []
    faces = []
    face_mats = []
    
    # Helpers
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    def add_cone_local(bx, by, bz, r_base, h, mat_idx, steps=8):
        v_off = len(verts)
        verts.append((bx, by, bz + h))
        for s in range(steps):
            ang = 2 * math.pi * s / steps
            verts.append((bx + r_base * math.cos(ang), by + r_base * math.sin(ang), bz))
        for s in range(steps):
            ns = (s + 1) % steps
            faces.append((v_off + 0, v_off + 1 + s, v_off + 1 + ns))
            face_mats.append(mat_idx)
        bot_face = []
        for s in range(steps):
            bot_face.append(v_off + 1 + (steps - 1 - s))
        faces.append(tuple(bot_face))
        face_mats.append(mat_idx)

    # High Jump
    mx, my, mz = hj_x, hj_y, 0.05
    mw, md, mh = 6.0, 4.0, 0.8
    
    # Base Mat (Modular foam block division: 3 separate blocks of 2.0m width)
    for seg_idx in range(3):
        seg_x = mx - 2.0 + seg_idx * 2.0
        # Foam base
        add_box_local(seg_x, my, mz + 0.4, 1.96, 3.96, 0.78, 0)
        # Cover on top of each segment
        add_box_local(seg_x, my, mz + 0.80, 1.98, 3.98, 0.04, 0)
        
    # Rear safety extensions (surrounding the standards)
    add_box_local(mx - 2.5, my - 1.5, mz + 0.4, 0.8, 0.8, 0.8, 0)
    add_box_local(mx + 2.5, my - 1.5, mz + 0.4, 0.8, 0.8, 0.8, 0)
    
    # 2. Standards with heavy T-bases, safety padding, and tick marks
    for sx in [-3.2, 3.2]:
        v_std = len(verts)
        sw, sd, sh = 0.1, 0.1, 2.5
        for dx, dy, dz in [(-sw/2, -sd/2, 0), (sw/2, -sd/2, 0), (sw/2, sd/2, 0), (-sw/2, sd/2, 0),
                           (-sw/2, -sd/2, sh), (sw/2, -sd/2, sh), (sw/2, sd/2, sh), (-sw/2, sd/2, sh)]:
            verts.append((mx + sx + dx, my - 1.0 + dy, mz + dz))
        faces.append((v_std + 0, v_std + 1, v_std + 5, v_std + 4))
        faces.append((v_std + 1, v_std + 2, v_std + 6, v_std + 5))
        faces.append((v_std + 2, v_std + 3, v_std + 7, v_std + 6))
        faces.append((v_std + 3, v_std + 0, v_std + 4, v_std + 7))
        faces.append((v_std + 0, v_std + 3, v_std + 2, v_std + 1))
        faces.append((v_std + 4, v_std + 5, v_std + 6, v_std + 7))
        for _ in range(6): face_mats.append(1) # metal
        
        # Heavy T-shape metal base plate on ground
        add_box_local(mx + sx, my - 1.0, mz + 0.015, 0.4, 0.6, 0.03, 1) # base plate
        
        # Upright base safety padding (foam box wrapped around base)
        add_box_local(mx + sx, my - 1.0, mz + 0.35, 0.45, 0.45, 0.65, 0) # blue foam
        
        # Bracket support hooks pointing inwards at crossbar height
        br_w = 0.08
        bx = mx + sx - (0.05 if sx > 0 else -0.05)
        add_box_local(bx, my - 1.0, mz + 2.2 - 0.02, br_w, 0.04, 0.02, 1) # metal bracket
        
        # Height measurement ticks (alternating stripes)
        for h_tick in [0.8, 1.1, 1.4, 1.7, 2.0, 2.3]:
            add_box_local(mx + sx, my - 1.0, mz + h_tick, 0.11, 0.11, 0.02, 4) # white tick
            
    # 3. Height measuring stick next to standards
    add_box_local(mx - 3.6, my - 1.0, mz + 1.25, 0.04, 0.04, 2.5, 1) # tall metal measuring pole
    add_box_local(mx - 3.6, my - 1.0, mz + 2.2, 0.16, 0.08, 0.02, 3) # slider height cursor (orange)

    # 4. Officials' Table, Chair and result clipboard
    add_box_local(mx - 4.6, my + 1.2, mz + 0.35, 0.5, 0.7, 0.7, 1) # Table frame
    add_box_local(mx - 4.6, my + 1.2, mz + 0.71, 0.52, 0.72, 0.02, 6) # Table top concrete/grey plastic
    add_box_local(mx - 4.5, my + 1.2, mz + 0.73, 0.22, 0.32, 0.015, 4) # Clipboard white paper sheet
    add_box_local(mx - 4.6, my + 0.5, mz + 0.02, 0.36, 0.36, 0.04, 1) # chair base
    add_box_local(mx - 4.6, my + 0.5, mz + 0.45, 0.38, 0.38, 0.82, 0) # chair blue plastic body
    
    # 5. Athlete Bench and bags next to mat
    add_box_local(mx + 4.6, my + 0.0, mz + 0.2, 0.4, 1.8, 0.4, 1) # bench steel supports
    add_box_local(mx + 4.6, my + 0.0, mz + 0.42, 0.36, 1.76, 0.04, 3) # wood seating plank
    # Duffel bag on bench (blue foam)
    add_box_local(mx + 4.6, my - 0.4, mz + 0.52, 0.24, 0.45, 0.16, 0)
    add_box_local(mx + 4.6, my - 0.4, mz + 0.61, 0.02, 0.32, 0.03, 1) # metal bag handle

    # 6. Crossbar with rubber end caps
    v_bar = len(verts)
    bw, bd, bh = 6.4, 0.03, 0.03
    by = my - 1.0
    bz = mz + 2.2
    for dx, dy, dz in [(-bw/2, -bd/2, -bh/2), (bw/2, -bd/2, -bh/2), (bw/2, bd/2, -bh/2), (-bw/2, bd/2, -bh/2),
                       (-bw/2, -bd/2, bh/2), (bw/2, -bd/2, bh/2), (bw/2, bd/2, bh/2), (-bw/2, bd/2, bh/2)]:
        verts.append((mx + dx, by + dy, bz + dz))
    faces.append((v_bar + 0, v_bar + 1, v_bar + 5, v_bar + 4))
    faces.append((v_bar + 1, v_bar + 2, v_bar + 6, v_bar + 5))
    faces.append((v_bar + 2, v_bar + 3, v_bar + 7, v_bar + 6))
    faces.append((v_bar + 3, v_bar + 0, v_bar + 4, v_bar + 7))
    faces.append((v_bar + 0, v_bar + 3, v_bar + 2, v_bar + 1))
    faces.append((v_bar + 4, v_bar + 5, v_bar + 6, v_bar + 7))
    for _ in range(6): face_mats.append(1) # metal crossbar
    
    # End caps (rubber feet resting on brackets)
    add_box_local(mx - 3.2, by, bz, 0.06, 0.12, 0.04, 1) # black rubber end cap left
    add_box_local(mx + 3.2, by, bz, 0.06, 0.12, 0.04, 1) # black rubber end cap right

    # 7. High Jump Fan-Shaped Runway markings on ground (white lines)
    for radius_m in [15.0, 20.0]:
        ang_steps = 12
        for s in range(ang_steps):
            ang1 = math.radians(200 + (140 / ang_steps) * s)
            ang2 = math.radians(200 + (140 / ang_steps) * (s + 1))
            ax1, ay1 = mx + radius_m * math.cos(ang1), by + radius_m * math.sin(ang1)
            ax2, ay2 = mx + radius_m * math.cos(ang2), by + radius_m * math.sin(ang2)
            add_cylinder_between_points(verts, faces, face_mats, 4, (ax1, ay1, mz + 0.002), (ax2, ay2, mz + 0.002), 0.03, steps=3)
            
    for ang_deg in [200, 340]:
        ang = math.radians(ang_deg)
        ax1, ay1 = mx + 3.0 * math.cos(ang), by + 3.0 * math.sin(ang)
        ax2, ay2 = mx + 20.0 * math.cos(ang), by + 20.0 * math.sin(ang)
        add_cylinder_between_points(verts, faces, face_mats, 4, (ax1, ay1, mz + 0.002), (ax2, ay2, mz + 0.002), 0.03, steps=3)

    # 8. HJ Height Scoreboard next to mat
    add_box_local(mx + 3.5, my - 2.5, mz + 0.02, 0.3, 0.3, 0.04, 1) # base
    add_box_local(mx + 3.5, my - 2.5, mz + 0.6, 0.05, 0.05, 1.2, 1) # post
    add_box_local(mx + 3.5, my - 2.5, mz + 1.2, 0.8, 0.1, 0.4, 1) # display frame
    add_box_local(mx + 3.5, my - 2.5 - 0.052, mz + 1.2, 0.76, 0.01, 0.36, 3) # glowing screen (index 3 - orange)

    # 9. Officials' red and white flags next to mat
    add_box_local(mx - 3.8, my + 1.5, mz + 0.02, 0.2, 0.2, 0.04, 1) # flag base
    add_box_local(mx - 3.8, my + 1.5, mz + 0.6, 0.02, 0.02, 1.2, 1) # pole
    add_box_local(mx - 3.8, my + 1.6, mz + 1.05, 0.01, 0.25, 0.15, 5) # red fabric
    
    add_box_local(mx + 3.8, my + 1.5, mz + 0.02, 0.2, 0.2, 0.04, 1) # flag base
    add_box_local(mx + 3.8, my + 1.5, mz + 0.6, 0.02, 0.02, 1.2, 1) # pole
    add_box_local(mx + 3.8, my + 1.6, mz + 1.05, 0.01, 0.25, 0.15, 4) # white fabric
    
    # 10. Starter marker cone (Orange)
    add_cone_local(mx - 3.8, my - 1.5, mz, 0.15, 0.35, 3) # orange cone

    # Throw Cage (concentric at (cage_x, cage_y) = (0.0, -55.0))
    cx, cy, cz = cage_x, cage_y, 0.05
    radius_cage = 4.0
    poles_angles = [math.radians(a) for a in [120, 157.5, 195, 232.5, 270, 307.5, 345, 22.5, 60]]
    
    # helper for concrete pad & raised iron rims
    def add_circle_pad(ccx, ccy, r_inner, r_outer, mat_concrete_idx, mat_rim_idx):
        v_start = len(verts)
        verts.append((ccx, ccy, cz + 0.005)) # center
        for s in range(32):
            ang = 2 * math.pi * s / 32
            verts.append((ccx + r_inner * math.cos(ang), ccy + r_inner * math.sin(ang), cz + 0.005))
        for s in range(32):
            ns = (s + 1) % 32
            faces.append((v_start, v_start + 1 + s, v_start + 1 + ns))
            face_mats.append(mat_concrete_idx)
        
        v_rim = len(verts)
        for s in range(32):
            ang = 2 * math.pi * s / 32
            cos_a, sin_a = math.cos(ang), math.sin(ang)
            verts.append((ccx + r_inner * cos_a, ccy + r_inner * sin_a, cz))
            verts.append((ccx + r_outer * cos_a, ccy + r_outer * sin_a, cz))
            verts.append((ccx + r_inner * cos_a, ccy + r_inner * sin_a, cz + 0.03))
            verts.append((ccx + r_outer * cos_a, ccy + r_outer * sin_a, cz + 0.03))
        for s in range(32):
            ns = (s + 1) % 32
            off = v_rim + s * 4
            noff = v_rim + ns * 4
            faces.append((off + 2, noff + 2, noff + 3, off + 3)) # top
            faces.append((off + 0, off + 2, noff + 2, noff + 0)) # inner
            faces.append((off + 1, noff + 1, noff + 3, off + 3)) # outer
            for _ in range(3): face_mats.append(mat_rim_idx)

    # Add Discus Circle (mat_concrete is index 6, mat_metal is 1)
    add_circle_pad(cx, cy, 1.25, 1.27, 6, 1)
    # Add Hammer Circle slightly behind
    add_circle_pad(cx, cy - 1.5, 1.0675, 1.0875, 6, 1)

    pole_positions = []
    for ang in poles_angles:
        px = cx + radius_cage * math.cos(ang)
        py = cy + radius_cage * math.sin(ang)
        pole_positions.append((px, py))
        
        v_pole = len(verts)
        pw, pd, ph = 0.15, 0.15, 6.0
        for dx, dy, dz in [(-pw/2, -pd/2, 0), (pw/2, -pd/2, 0), (pw/2, pd/2, 0), (-pw/2, pd/2, 0),
                           (-pw/2, -pd/2, ph), (pw/2, -pd/2, ph), (pw/2, pd/2, ph), (-pw/2, pd/2, ph)]:
            verts.append((px + dx, py + dy, cz + dz))
        faces.append((v_pole + 0, v_pole + 1, v_pole + 5, v_pole + 4))
        faces.append((v_pole + 1, v_pole + 2, v_pole + 6, v_pole + 5))
        faces.append((v_pole + 2, v_pole + 3, v_pole + 7, v_pole + 6))
        faces.append((v_pole + 3, v_pole + 0, v_pole + 4, v_pole + 7))
        faces.append((v_pole + 0, v_pole + 3, v_pole + 2, v_pole + 1))
        faces.append((v_pole + 4, v_pole + 5, v_pole + 6, v_pole + 7))
        for _ in range(6): face_mats.append(1) # metal
        
        # Pulley cylinder on top of column
        add_box_local(px, py, cz + 6.04, 0.2, 0.08, 0.08, 1) # pulley block
        
        # Bracing cables (to ground at 1.18x radius)
        add_cylinder_between_points(verts, faces, face_mats, 1, (px, py, cz + 6.0), (px * 1.18, py * 1.18, cz), 0.015, steps=3)
        
    # Standard Cage Net
    for p_i in range(len(pole_positions) - 1):
        p1 = pole_positions[p_i]
        p2 = pole_positions[p_i + 1]
        
        v_net = len(verts)
        verts.append((p1[0], p1[1], cz))
        verts.append((p2[0], p2[1], cz))
        verts.append((p2[0], p2[1], cz + 5.5))
        verts.append((p1[0], p1[1], cz + 5.5))
        
        faces.append((v_net + 0, v_net + 1, v_net + 2, v_net + 3))
        face_mats.append(2) # net
        
    # Movable Cage Gates (for protecting left/right handed throwers)
    ang_gate1 = math.radians(120 - 35)
    g1_end_x = pole_positions[0][0] + 2.2 * math.cos(ang_gate1)
    g1_end_y = pole_positions[0][1] + 2.2 * math.sin(ang_gate1)
    
    # Gate 1 Pole
    v_gp1 = len(verts)
    gph = 6.0
    for dx, dy, dz in [(-0.1, -0.1, 0), (0.1, -0.1, 0), (0.1, 0.1, 0), (-0.1, 0.1, 0),
                       (-0.1, -0.1, gph), (0.1, -0.1, gph), (0.1, 0.1, gph), (-0.1, 0.1, gph)]:
        verts.append((g1_end_x + dx, g1_end_y + dy, cz + dz))
    faces.append((v_gp1 + 0, v_gp1 + 1, v_gp1 + 5, v_gp1 + 4))
    faces.append((v_gp1 + 1, v_gp1 + 2, v_gp1 + 6, v_gp1 + 5))
    faces.append((v_gp1 + 2, v_gp1 + 3, v_gp1 + 7, v_gp1 + 6))
    faces.append((v_gp1 + 3, v_gp1 + 0, v_gp1 + 4, v_gp1 + 7))
    faces.append((v_gp1 + 0, v_gp1 + 3, v_gp1 + 2, v_gp1 + 1))
    faces.append((v_gp1 + 4, v_gp1 + 5, v_gp1 + 6, v_gp1 + 7))
    for _ in range(6): face_mats.append(1) # metal
    
    # Hinges for Gate 1
    add_box_local(pole_positions[0][0], pole_positions[0][1], cz + 1.5, 0.25, 0.25, 0.12, 1)
    add_box_local(pole_positions[0][0], pole_positions[0][1], cz + 4.5, 0.25, 0.25, 0.12, 1)
    # Caster wheel for Gate 1
    add_box_local(g1_end_x, g1_end_y, cz + 0.12, 0.12, 0.12, 0.15, 1)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (g1_end_x, g1_end_y, cz + 0.05), (0.05, 0.05, 0.05), rings=3, segments=4)
    
    # Gate 1 Net
    v_gn1 = len(verts)
    verts.append((pole_positions[0][0], pole_positions[0][1], cz))
    verts.append((g1_end_x, g1_end_y, cz))
    verts.append((g1_end_x, g1_end_y, cz + 5.5))
    verts.append((pole_positions[0][0], pole_positions[0][1], cz + 5.5))
    faces.append((v_gn1 + 0, v_gn1 + 1, v_gn1 + 2, v_gn1 + 3))
    face_mats.append(2) # net
    
    # Gate 2: Pivots from Pole 8 (at 60 deg) slightly inwards
    ang_gate2 = math.radians(60 + 35)
    g2_end_x = pole_positions[-1][0] + 2.2 * math.cos(ang_gate2)
    g2_end_y = pole_positions[-1][1] + 2.2 * math.sin(ang_gate2)
    
    # Gate 2 Pole
    v_gp2 = len(verts)
    for dx, dy, dz in [(-0.1, -0.1, 0), (0.1, -0.1, 0), (0.1, 0.1, 0), (-0.1, 0.1, 0),
                       (-0.1, -0.1, gph), (0.1, -0.1, gph), (0.1, 0.1, gph), (-0.1, 0.1, gph)]:
        verts.append((g2_end_x + dx, g2_end_y + dy, cz + dz))
    faces.append((v_gp2 + 0, v_gp2 + 1, v_gp2 + 5, v_gp2 + 4))
    faces.append((v_gp2 + 1, v_gp2 + 2, v_gp2 + 6, v_gp2 + 5))
    faces.append((v_gp2 + 2, v_gp2 + 3, v_gp2 + 7, v_gp2 + 6))
    faces.append((v_gp2 + 3, v_gp2 + 0, v_gp2 + 4, v_gp2 + 7))
    faces.append((v_gp2 + 0, v_gp2 + 3, v_gp2 + 2, v_gp2 + 1))
    faces.append((v_gp2 + 4, v_gp2 + 5, v_gp2 + 6, v_gp2 + 7))
    for _ in range(6): face_mats.append(1) # metal
    
    # Hinges for Gate 2
    add_box_local(pole_positions[-1][0], pole_positions[-1][1], cz + 1.5, 0.25, 0.25, 0.12, 1)
    add_box_local(pole_positions[-1][0], pole_positions[-1][1], cz + 4.5, 0.25, 0.25, 0.12, 1)
    # Caster wheel for Gate 2
    add_box_local(g2_end_x, g2_end_y, cz + 0.12, 0.12, 0.12, 0.15, 1)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (g2_end_x, g2_end_y, cz + 0.05), (0.05, 0.05, 0.05), rings=3, segments=4)
    
    # Gate 2 Net
    v_gn2 = len(verts)
    verts.append((pole_positions[-1][0], pole_positions[-1][1], cz))
    verts.append((g2_end_x, g2_end_y, cz))
    verts.append((g2_end_x, g2_end_y, cz + 5.5))
    verts.append((pole_positions[-1][0], pole_positions[-1][1], cz + 5.5))
    faces.append((v_gn2 + 0, v_gn2 + 1, v_gn2 + 2, v_gn2 + 3))
    face_mats.append(2) # net

    # 11. Caution Throwing area sign board
    add_box_local(cx + 4.5, cy - 4.5, cz + 0.02, 0.3, 0.3, 0.04, 1) # base
    add_box_local(cx + 4.5, cy - 4.5, cz + 0.6, 0.04, 0.04, 1.2, 1) # post
    add_box_local(cx + 4.5, cy - 4.5, cz + 1.1, 0.6, 0.04, 0.4, 3) # orange board
    add_box_local(cx + 4.5, cy - 4.5 - 0.021, cz + 1.1, 0.54, 0.002, 0.34, 4) # white sign label face

    # 12. Discus & Hammer implements rack next to cage
    rx_rack, ry_rack = cx + 5.0, cy - 2.0
    add_box_local(rx_rack, ry_rack, cz + 0.02, 0.3, 0.6, 0.04, 1) # rack base
    add_box_local(rx_rack, ry_rack - 0.25, cz + 0.4, 0.04, 0.04, 0.8, 1) # vertical post L
    add_box_local(rx_rack, ry_rack + 0.25, cz + 0.4, 0.04, 0.04, 0.8, 1) # vertical post R
    add_box_local(rx_rack, ry_rack, cz + 0.78, 0.02, 0.54, 0.02, 1) # top bar
    add_box_local(rx_rack, ry_rack, cz + 0.4, 0.02, 0.54, 0.02, 1) # mid bar
    # Discus plates (rest on bars)
    add_box_local(rx_rack, ry_rack - 0.1, cz + 0.52, 0.22, 0.03, 0.22, 0) # blue discus
    add_box_local(rx_rack, ry_rack + 0.1, cz + 0.52, 0.22, 0.03, 0.22, 3) # orange discus
    # Hammer balls (rest on base) with detailed metal handles/wires
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (rx_rack, ry_rack - 0.18, cz + 0.1), (0.08, 0.08, 0.08), rings=4, segments=6)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (rx_rack, ry_rack + 0.18, cz + 0.1), (0.08, 0.08, 0.08), rings=4, segments=6)
    # Hammer wires (short thin cylinders pointing up-right)
    add_cylinder_between_points(verts, faces, face_mats, 1, (rx_rack, ry_rack - 0.18, cz + 0.18), (rx_rack, ry_rack - 0.18, cz + 0.35), 0.005, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 1, (rx_rack, ry_rack + 0.18, cz + 0.18), (rx_rack, ry_rack + 0.18, cz + 0.35), 0.005, steps=3)

    # 13. Wheeled portable javelin rack and official infield flags (Phase 3)
    add_box_local(cx + 6.0, cy + 2.0, cz + 0.05, 0.4, 1.0, 0.1, 1)
    add_box_local(cx + 5.8, cy + 1.6, cz + 0.05, 0.05, 0.1, 0.1, 1)
    add_box_local(cx + 6.2, cy + 1.6, cz + 0.05, 0.05, 0.1, 0.1, 1)
    add_box_local(cx + 5.8, cy + 2.4, cz + 0.05, 0.05, 0.1, 0.1, 1)
    add_box_local(cx + 6.2, cy + 2.4, cz + 0.05, 0.05, 0.1, 0.1, 1)
    add_box_local(cx + 5.9, cy + 1.8, cz + 0.5, 0.08, 0.08, 0.8, 1)
    add_box_local(cx + 6.1, cy + 1.8, cz + 0.5, 0.08, 0.08, 0.8, 1)
    add_box_local(cx + 5.9, cy + 2.2, cz + 0.5, 0.08, 0.08, 0.8, 1)
    add_box_local(cx + 6.1, cy + 2.2, cz + 0.5, 0.08, 0.08, 0.8, 1)
    add_cylinder_between_points(verts, faces, face_mats, 3, (cx + 5.9, cy + 1.8, cz + 0.1), (cx + 5.9, cy + 1.8, cz + 2.4), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx + 6.1, cy + 1.8, cz + 0.1), (cx + 6.1, cy + 1.8, cz + 2.5), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 3, (cx + 5.9, cy + 2.2, cz + 0.1), (cx + 5.9, cy + 2.2, cz + 2.3), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx + 6.1, cy + 2.2, cz + 0.1), (cx + 6.1, cy + 2.2, cz + 2.6), 0.015, steps=3)

    flag_positions = [
        (cx + 12.0, cy + 25.0, 5),
        (cx - 12.0, cy + 25.0, 4),
        (cx + 16.0, cy + 40.0, 4),
        (cx - 16.0, cy + 40.0, 5)
    ]
    for idx, (fx, fy, f_mat) in enumerate(flag_positions):
        fz = get_terrain_height(fx, fy)
        add_cylinder_between_points(verts, faces, face_mats, 1, (fx, fy, fz), (fx, fy, fz + 0.8), 0.015, steps=3)
        v_flag = len(verts)
        verts.append((fx, fy, fz + 0.8))
        verts.append((fx, fy, fz + 0.65))
        verts.append((fx + 0.18, fy + 0.08, fz + 0.725))
        faces.append((v_flag, v_flag + 1, v_flag + 2))
        face_mats.append(f_mat)

    # High-tech LED status indicator lights on cage posts
    # Red LED = index 8 (Wavelight_Red), Green LED = index 7 (Wavelight_Green)
    # 1. Gate 1 end pole
    add_box_local(g1_end_x, g1_end_y, cz + 3.0, 0.16, 0.16, 0.08, 8, rz=ang_gate1)
    add_box_local(g1_end_x, g1_end_y, cz + 2.7, 0.16, 0.16, 0.08, 7, rz=ang_gate1)
    # 2. Gate 2 end pole
    add_box_local(g2_end_x, g2_end_y, cz + 3.0, 0.16, 0.16, 0.08, 8, rz=ang_gate2)
    add_box_local(g2_end_x, g2_end_y, cz + 2.7, 0.16, 0.16, 0.08, 7, rz=ang_gate2)
    # 3. Main pillar 0
    px0, py0 = pole_positions[0]
    add_box_local(px0, py0, cz + 3.0, 0.20, 0.20, 0.10, 8, rz=poles_angles[0])
    add_box_local(px0, py0, cz + 2.7, 0.20, 0.20, 0.10, 7, rz=poles_angles[0])
    # 4. Main pillar 8
    px8, py8 = pole_positions[-1]
    add_box_local(px8, py8, cz + 3.0, 0.20, 0.20, 0.10, 8, rz=poles_angles[-1])
    add_box_local(px8, py8, cz + 2.7, 0.20, 0.20, 0.10, 7, rz=poles_angles[-1])

    # Phase 8: Runway Wind Indicator Socks
    windsock_positions = [
        (-36.5, -45.0), # Long Jump runway
        (-14.0, 52.0)   # Javelin / Pole Vault runway
    ]
    
    for ws_x, ws_y in windsock_positions:
        # Base (index 1 - metal)
        add_box_local(ws_x, ws_y, cz + 0.015, 0.35, 0.35, 0.03, 1)
        # Vertical pole (index 1)
        add_cylinder_between_points(verts, faces, face_mats, 1, (ws_x, ws_y, cz), (ws_x, ws_y, cz + 1.8), 0.02, steps=4)
        # Swivel mount (index 1)
        add_box_local(ws_x, ws_y, cz + 1.84, 0.1, 0.1, 0.08, 1)
        # Orange/White striped wind sock blowing East
        add_box_local(ws_x + 0.18, ws_y, cz + 1.84, 0.35, 0.18, 0.18, 3) # orange stripe
        add_box_local(ws_x + 0.52, ws_y, cz + 1.84, 0.35, 0.12, 0.12, 4) # white stripe

    mesh = bpy.data.meshes.new("Trackside_Equipment_Mesh")
    obj = bpy.data.objects.new("Trackside_Equipment", mesh)
    bpy.context.collection.objects.link(obj)
    
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_blue)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_net)
    
    # Append additional detail materials
    mat_orange = bpy.data.materials.get("Stadium_Orange")
    if mat_orange:
        obj.data.materials.append(mat_orange)
    else:
        obj.data.materials.append(material_blue) # fallback index 3
        
    mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    if mat_white:
        obj.data.materials.append(mat_white)
    else:
        obj.data.materials.append(material_metal) # fallback index 4
        
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red)
    else:
        obj.data.materials.append(material_blue) # fallback index 5

    mat_concrete = bpy.data.materials.get("Stadium_Concrete")
    if mat_concrete:
        obj.data.materials.append(mat_concrete) # index 6
    else:
        obj.data.materials.append(material_metal)

    mat_led_g = bpy.data.materials.get("Wavelight_Green")
    if mat_led_g:
        obj.data.materials.append(mat_led_g) # index 7
    else:
        obj.data.materials.append(material_metal)
        
    mat_led_r = bpy.data.materials.get("Wavelight_Red")
    if mat_led_r:
        obj.data.materials.append(mat_led_r) # index 8
    else:
        obj.data.materials.append(material_blue)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_victory_podium(name, x, y, z, material_metal, material_wood, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    positions = [(0.0, 0.0, 0.6, 1.2), (0.0, -1.1, 0.4, 1.0), (0.0, 1.1, 0.25, 1.0)]
    for idx, (px, py, ph, pw) in enumerate(positions):
        v_off = len(verts)
        pd = 1.0
        
        for dx, dy, dz in [(-pw/2, -pd/2, 0), (pw/2, -pd/2, 0), (pw/2, pd/2, 0), (-pw/2, pd/2, 0),
                           (-pw/2, -pd/2, ph), (pw/2, -pd/2, ph), (pw/2, pd/2, ph), (-pw/2, pd/2, ph)]:
            verts.append((x + px + dx, y + py + dy, z + dz))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        
        for _ in range(5): face_mats.append(0)
        face_mats.append(1)
        
    # Media Backdrop Wall
    v_wall = len(verts)
    ww = 5.0
    wt = 0.08
    wh = 2.4
    w_offset_x = 1.2
    
    for dx, dy, dz in [(-wt/2, -ww/2, 0), (wt/2, -ww/2, 0), (wt/2, ww/2, 0), (-wt/2, ww/2, 0),
                       (-wt/2, -ww/2, wh), (wt/2, -ww/2, wh), (wt/2, ww/2, wh), (-wt/2, ww/2, wh)]:
        verts.append((x + w_offset_x + dx, y + dy, z + dz))
        
    faces.append((v_wall + 0, v_wall + 1, v_wall + 5, v_wall + 4))
    faces.append((v_wall + 1, v_wall + 2, v_wall + 6, v_wall + 5))
    faces.append((v_wall + 2, v_wall + 3, v_wall + 7, v_wall + 6))
    faces.append((v_wall + 3, v_wall + 0, v_wall + 4, v_wall + 7))
    faces.append((v_wall + 0, v_wall + 3, v_wall + 2, v_wall + 1))
    faces.append((v_wall + 4, v_wall + 5, v_wall + 6, v_wall + 7))
    
    face_mats.append(0)
    face_mats.append(0)
    face_mats.append(2) # blue graphic screen
    face_mats.append(0)
    face_mats.append(0)
    face_mats.append(0)
    
    for sy in [-2.0, 2.0]:
        v_sup = len(verts)
        sw, sd, sh = 0.1, 0.1, 1.2
        for dx, dy, dz in [(-sw/2, -sd/2, -sh), (sw/2, -sd/2, -sh), (sw/2, sd/2, -sh), (-sw/2, sd/2, -sh),
                           (-sw/2, -sd/2, 0), (sw/2, -sd/2, 0), (sw/2, sd/2, 0), (-sw/2, sd/2, 0)]:
            verts.append((x + w_offset_x + dx, y + sy + dy, z + dz))
        faces.append((v_sup + 0, v_sup + 1, v_sup + 5, v_sup + 4))
        faces.append((v_sup + 1, v_sup + 2, v_sup + 6, v_sup + 5))
        faces.append((v_sup + 2, v_sup + 3, v_sup + 7, v_sup + 6))
        faces.append((v_sup + 3, v_sup + 0, v_sup + 4, v_sup + 7))
        faces.append((v_sup + 0, v_sup + 3, v_sup + 2, v_sup + 1))
        faces.append((v_sup + 4, v_sup + 5, v_sup + 6, v_sup + 7))
        for _ in range(6): face_mats.append(0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blue)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_pole_vault(name, x, y, z, material_blue, material_metal, rz=0.0):
    verts = []
    faces = []
    face_mats = []
    
    # Helpers
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # 1. Tartan runway on grass: 1.22m wide, 40m long (from y-43.4 to y-3.4)
    # material_blue = slot 0, material_metal = slot 1, mat_white = slot 2, mat_red/tartan = slot 3
    add_box_local(x, y - 23.4, z - 0.03, 1.22, 40.0, 0.04, 3) # Tartan base
    # White boundary lines
    add_box_local(x - 0.61, y - 23.4, z - 0.01, 0.05, 40.0, 0.005, 2)
    add_box_local(x + 0.61, y - 23.4, z - 0.01, 0.05, 40.0, 0.005, 2)

    # 2. Main Mat: 6.0m wide, 3.6m deep, 0.8m high
    mw, md, mh = 6.0, 3.6, 0.8
    v_mat = len(verts)
    my_main = y + 0.8
    for dx, dy, dz in [(-mw/2, -md/2, 0), (mw/2, -md/2, 0), (mw/2, md/2, 0), (-mw/2, md/2, 0),
                       (-mw/2, -md/2, mh), (mw/2, -md/2, mh), (mw/2, md/2, mh), (-mw/2, md/2, mh)]:
        verts.append((x + dx, my_main + dy, z + dz))
    faces.append((v_mat + 0, v_mat + 1, v_mat + 5, v_mat + 4))
    faces.append((v_mat + 1, v_mat + 2, v_mat + 6, v_mat + 5))
    faces.append((v_mat + 2, v_mat + 3, v_mat + 7, v_mat + 6))
    faces.append((v_mat + 3, v_mat + 0, v_mat + 4, v_mat + 7))
    faces.append((v_mat + 0, v_mat + 3, v_mat + 2, v_mat + 1))
    faces.append((v_mat + 4, v_mat + 5, v_mat + 6, v_mat + 7))
    for _ in range(6): face_mats.append(0) # Blue mat
    
    # Left front breast (sloped section)
    lx, ly = 1.8, 2.0
    bx_l, by_l = x - 2.1, y - 2.0
    v_l = len(verts)
    verts.append((bx_l - lx/2, by_l - ly/2, z))
    verts.append((bx_l + lx/2, by_l - ly/2, z))
    verts.append((bx_l + lx/2, by_l + ly/2, z))
    verts.append((bx_l - lx/2, by_l + ly/2, z))
    verts.append((bx_l - lx/2, by_l - ly/2, z + 0.2)) # front left
    verts.append((bx_l + lx/2, by_l - ly/2, z + 0.2)) # front right
    verts.append((bx_l + lx/2, by_l + ly/2, z + 0.8)) # back right
    verts.append((bx_l - lx/2, by_l + ly/2, z + 0.8)) # back left
    faces.append((v_l + 0, v_l + 1, v_l + 5, v_l + 4))
    faces.append((v_l + 1, v_l + 2, v_l + 6, v_l + 5))
    faces.append((v_l + 2, v_l + 3, v_l + 7, v_l + 6))
    faces.append((v_l + 3, v_l + 0, v_l + 4, v_l + 7))
    faces.append((v_l + 0, v_l + 3, v_l + 2, v_l + 1))
    faces.append((v_l + 4, v_l + 5, v_l + 6, v_l + 7))
    for _ in range(6): face_mats.append(0)
    
    # Right front breast (sloped section)
    bx_r, by_r = x + 2.1, y - 2.0
    v_r = len(verts)
    verts.append((bx_r - lx/2, by_r - ly/2, z))
    verts.append((bx_r + lx/2, by_r - ly/2, z))
    verts.append((bx_r + lx/2, by_r + ly/2, z))
    verts.append((bx_r - lx/2, by_r + ly/2, z))
    verts.append((bx_r - lx/2, by_r - ly/2, z + 0.2))
    verts.append((bx_r + lx/2, by_r - ly/2, z + 0.2))
    verts.append((bx_r + lx/2, by_r + ly/2, z + 0.8))
    verts.append((bx_r - lx/2, by_r + ly/2, z + 0.8))
    faces.append((v_r + 0, v_r + 1, v_r + 5, v_r + 4))
    faces.append((v_r + 1, v_r + 2, v_r + 6, v_r + 5))
    faces.append((v_r + 2, v_r + 3, v_r + 7, v_r + 6))
    faces.append((v_r + 3, v_r + 0, v_r + 4, v_r + 7))
    faces.append((v_r + 0, v_r + 3, v_r + 2, v_r + 1))
    faces.append((v_r + 4, v_r + 5, v_r + 6, v_r + 7))
    for _ in range(6): face_mats.append(0)

    # Tracks for movable standards
    for sx in [-3.5, 3.5]:
        add_box_local(x + sx, y - 0.5, z + 0.015, 0.16, 2.0, 0.03, 1) # metal track rail
        
    # Tall standards, safety padding and hand wheels
    for sx in [-3.5, 3.5]:
        v_std = len(verts)
        sw, sd, sh = 0.12, 0.12, 6.5
        for dx, dy, dz in [(-sw/2, -sd/2, 0), (sw/2, -sd/2, 0), (sw/2, sd/2, 0), (-sw/2, sd/2, 0),
                           (-sw/2, -sd/2, sh), (sw/2, -sd/2, sh), (sw/2, sd/2, sh), (-sw/2, sd/2, sh)]:
            verts.append((x + sx + dx, y - 1.0 + dy, z + dz))
        faces.append((v_std + 0, v_std + 1, v_std + 5, v_std + 4))
        faces.append((v_std + 1, v_std + 2, v_std + 6, v_std + 5))
        faces.append((v_std + 2, v_std + 3, v_std + 7, v_std + 6))
        faces.append((v_std + 3, v_std + 0, v_std + 4, v_std + 7))
        faces.append((v_std + 0, v_std + 3, v_std + 2, v_std + 1))
        faces.append((v_std + 4, v_std + 5, v_std + 6, v_std + 7))
        for _ in range(6): face_mats.append(1)
        
        # Sliding Carriage base assembly details
        add_box_local(x + sx, y - 1.0, z + 0.04, 0.35, 0.35, 0.05, 1)
        
        # Double-post structural brace
        add_box_local(x + sx + (0.2 if sx < 0 else -0.2), y - 1.0, z + 3.0, 0.04, 0.04, 5.8, 1)
        
        # Safety padding wedge around standards base
        add_box_local(x + sx, y - 1.0, z + 0.4, 0.55, 0.55, 0.8, 0) # blue foam safety pad
        
        # Adjustment crank handle
        add_box_local(x + sx + (0.08 if sx < 0 else -0.08), y - 1.0, z + 1.2, 0.04, 0.12, 0.04, 1)
        
    # Judge's A-Frame Stepladder next to standard (folded, leaning)
    ladder_x = x + 3.9
    add_box_local(ladder_x, y - 1.5, z + 0.9, 0.04, 0.08, 1.8, 1)
    add_box_local(ladder_x + 0.12, y - 1.5, z + 0.9, 0.04, 0.08, 1.8, 1)
    for step_h in [0.3, 0.6, 0.9, 1.2, 1.5]:
        add_box_local(ladder_x + 0.06, y - 1.5, z + step_h, 0.12, 0.3, 0.02, 3)
        
    # Long Bar Setter Pole leaning against standard
    add_box_local(x - 3.8, y - 0.5, z + 2.0, 0.03, 0.03, 4.0, 1)
    add_box_local(x - 3.8, y - 0.5, z + 4.02, 0.16, 0.03, 0.04, 0)

    # Crossbar
    v_bar = len(verts)
    bw, bd, bh = 7.0, 0.03, 0.03
    by = y - 1.0
    bz = z + 5.8
    for dx, dy, dz in [(-bw/2, -bd/2, -bh/2), (bw/2, -bd/2, -bh/2), (bw/2, bd/2, -bh/2), (-bw/2, bd/2, -bh/2),
                       (-bw/2, -bd/2, bh/2), (bw/2, -bd/2, bh/2), (bw/2, bd/2, bh/2), (-bw/2, bd/2, bh/2)]:
        verts.append((x + dx, by + dy, bz + dz))
    faces.append((v_bar + 0, v_bar + 1, v_bar + 5, v_bar + 4))
    faces.append((v_bar + 1, v_bar + 2, v_bar + 6, v_bar + 5))
    faces.append((v_bar + 2, v_bar + 3, v_bar + 7, v_bar + 6))
    faces.append((v_bar + 3, v_bar + 0, v_bar + 4, v_bar + 7))
    faces.append((v_bar + 0, v_bar + 3, v_bar + 2, v_bar + 1))
    faces.append((v_bar + 4, v_bar + 5, v_bar + 6, v_bar + 7))
    for _ in range(6): face_mats.append(1)
    
    # Sloped planting box
    v_box = len(verts)
    bx, by_box, bz = x, y - 3.2, z
    y_front = by_box - 0.54
    y_back = by_box + 0.54
    
    verts.append((bx - 0.3, y_front, bz + 0.01))
    verts.append((bx + 0.3, y_front, bz + 0.01))
    verts.append((bx + 0.075, y_back, bz + 0.01))
    verts.append((bx - 0.075, y_back, bz + 0.01))
    verts.append((bx - 0.3, y_front, bz))
    verts.append((bx + 0.3, y_front, bz))
    verts.append((bx + 0.075, y_back, bz - 0.2))
    verts.append((bx - 0.075, y_back, bz - 0.2))
    
    faces.append((v_box + 0, v_box + 1, v_box + 5, v_box + 4))
    faces.append((v_box + 1, v_box + 2, v_box + 6, v_box + 5))
    faces.append((v_box + 2, v_box + 3, v_box + 7, v_box + 6))
    faces.append((v_box + 3, v_box + 0, v_box + 4, v_box + 7))
    faces.append((v_box + 4, v_box + 5, v_box + 6, v_box + 7))
    for _ in range(5): face_mats.append(1)
    
    # Protective Collar foam padding surrounding the planting box rim (yellow/orange foam)
    add_box_local(bx - 0.42, by_box, bz + 0.02, 0.15, 1.28, 0.04, 3) # left collar
    add_box_local(bx + 0.42, by_box, bz + 0.02, 0.15, 1.28, 0.04, 3) # right collar
    
    # Pole rack next to the runway - holds 5 poles
    rx_rack = x - 2.2
    add_box_local(rx_rack, y - 7.0, z + 0.3, 0.04, 0.04, 0.6, 1)
    add_box_local(rx_rack, y - 7.0, z + 0.02, 0.4, 0.2, 0.04, 1)
    add_box_local(rx_rack, y - 7.0, z + 0.6, 0.3, 0.04, 0.04, 1)
    
    add_box_local(rx_rack, y - 5.0, z + 0.3, 0.04, 0.04, 0.6, 1)
    add_box_local(rx_rack, y - 5.0, z + 0.02, 0.4, 0.2, 0.04, 1)
    add_box_local(rx_rack, y - 5.0, z + 0.6, 0.3, 0.04, 0.04, 1)
    
    # 5 fiberglass poles resting on pegs
    add_box_local(rx_rack - 0.12, y - 6.0, z + 0.64, 0.03, 2.6, 0.03, 0)
    add_box_local(rx_rack - 0.06, y - 6.0, z + 0.64, 0.03, 2.6, 0.03, 2)
    add_box_local(rx_rack,        y - 6.0, z + 0.64, 0.03, 2.6, 0.03, 3)
    add_box_local(rx_rack + 0.06, y - 6.0, z + 0.64, 0.03, 2.6, 0.03, 0)
    add_box_local(rx_rack + 0.12, y - 6.0, z + 0.64, 0.03, 2.6, 0.03, 2)

    # 3. Soft Pole Bag lying on the ground next to the runway (realistic equipment detail)
    bag_x, bag_y = x - 1.3, y - 20.0
    add_box_local(bag_x, bag_y, z + 0.14, 0.35, 4.5, 0.28, 0) # Navy blue bag
    add_box_local(bag_x, bag_y, z + 0.29, 0.02, 4.3, 0.02, 1) # Metal zipper line
    # Shoulder carrying strap loops
    add_box_local(bag_x, bag_y - 1.5, z + 0.29, 0.24, 0.04, 0.04, 1)
    add_box_local(bag_x, bag_y + 1.5, z + 0.29, 0.24, 0.04, 0.04, 1)
    # Poles sticking out of the open zipper at the end
    add_box_local(bag_x - 0.05, bag_y - 2.5, z + 0.18, 0.03, 0.8, 0.03, 2) # white pole
    add_box_local(bag_x + 0.05, bag_y - 2.6, z + 0.16, 0.03, 1.0, 0.03, 3) # orange pole
    
    # Athlete Bench next to runway
    bench_x = x - 3.2
    add_box_local(bench_x, y - 4.5, z + 0.2, 0.4, 1.4, 0.4, 1)
    add_box_local(bench_x, y - 4.5, z + 0.42, 0.36, 1.36, 0.04, 3)

    # PV height scoreboard next to runway
    add_box_local(x + 2.5, y - 4.5, z + 0.02, 0.3, 0.3, 0.04, 1)
    add_box_local(x + 2.5, y - 4.5, z + 0.6, 0.05, 0.05, 1.2, 1)
    add_box_local(x + 2.5, y - 4.5, z + 1.2, 0.8, 0.1, 0.4, 1)
    add_box_local(x + 2.5, y - 4.5 - 0.052, z + 1.2, 0.76, 0.01, 0.36, 3)

    # Wind indicator flag/ribbon
    add_box_local(x - 1.5, y - 4.5, z + 0.02, 0.15, 0.15, 0.03, 1)
    add_box_local(x - 1.5, y - 4.5, z + 0.75, 0.015, 0.015, 1.5, 1)
    add_box_local(x - 1.5, y - 4.5 + 0.12, z + 1.45, 0.005, 0.22, 0.06, 2)
    
    if rz != 0.0:
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for i in range(len(verts)):
            vx, vy, vz = verts[i]
            dx = vx - x
            dy = vy - y
            rx_val = dx * cos_z - dy * sin_z
            ry_val = dx * sin_z + dy * cos_z
            verts[i] = (x + rx_val, y + ry_val, vz)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_blue)
    obj.data.materials.append(material_metal)
    
    mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    if mat_white:
        obj.data.materials.append(mat_white)
    else:
        obj.data.materials.append(material_metal)
        
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red)
    else:
        obj.data.materials.append(material_blue)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_long_jump(name, x, y_start, y_end, z, material_sand, material_concrete, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    # Runway is in the middle, pits at the ends
    pit_length = 8.0
    y_start_run = y_start + pit_length
    y_end_run = y_end - pit_length
    rw_w = 2.44
    
    # 1. Runway base (slot 1: tartan/concrete)
    v_run = len(verts)
    for dx, dy, dz in [(-rw_w/2, y_start_run, 0), (rw_w/2, y_start_run, 0), (rw_w/2, y_end_run, 0), (-rw_w/2, y_end_run, 0),
                       (-rw_w/2, y_start_run, 0.02), (rw_w/2, y_start_run, 0.02), (rw_w/2, y_end_run, 0.02), (-rw_w/2, y_end_run, 0.02)]:
        verts.append((x + dx, dy, z + dz))
    faces.append((v_run + 0, v_run + 1, v_run + 5, v_run + 4))
    faces.append((v_run + 1, v_run + 2, v_run + 6, v_run + 5))
    faces.append((v_run + 2, v_run + 3, v_run + 7, v_run + 6))
    faces.append((v_run + 3, v_run + 0, v_run + 4, v_run + 7))
    faces.append((v_run + 0, v_run + 3, v_run + 2, v_run + 1))
    faces.append((v_run + 4, v_run + 5, v_run + 6, v_run + 7))
    for _ in range(6): face_mats.append(1)
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # White boundary lines along the runway edges (slot 3: white)
    add_box_local(x - rw_w/2, (y_start_run + y_end_run)/2, z + 0.02, 0.05, y_end_run - y_start_run, 0.002, 3)
    add_box_local(x + rw_w/2, (y_start_run + y_end_run)/2, z + 0.02, 0.05, y_end_run - y_start_run, 0.002, 3)

    # Takeoff Boards: Long Jump and Triple Jump (2.5m, 11m, 13m) at BOTH ends
    tb_w = 1.22
    tb_d = 0.2
    takeoff_distances = [2.5, 11.0, 13.0]
    
    # North boards (jumping Northwards into the North pit)
    for offset_x in [-0.61, 0.61]:
        for dist in takeoff_distances:
            tb_y = y_end_run - dist
            add_box_local(x + offset_x, tb_y, z + 0.018, tb_w + 0.04, tb_d + 0.12, 0.024, 1)
            
            v_tob = len(verts)
            for dx, dy, dz in [(-tb_w/2, tb_y - tb_d/2, 0.02), (tb_w/2, tb_y - tb_d/2, 0.02), 
                               (tb_w/2, tb_y + tb_d/2, 0.02), (-tb_w/2, tb_y + tb_d/2, 0.02),
                               (-tb_w/2, tb_y - tb_d/2, 0.03), (tb_w/2, tb_y - tb_d/2, 0.03), 
                               (tb_w/2, tb_y + tb_d/2, 0.03), (-tb_w/2, tb_y + tb_d/2, 0.03)]:
                verts.append((x + offset_x + dx, dy, z + dz))
            faces.append((v_tob + 0, v_tob + 1, v_tob + 5, v_tob + 4))
            faces.append((v_tob + 1, v_tob + 2, v_tob + 6, v_tob + 5))
            faces.append((v_tob + 2, v_tob + 3, v_tob + 7, v_tob + 6))
            faces.append((v_tob + 3, v_tob + 0, v_tob + 4, v_tob + 7))
            faces.append((v_tob + 0, v_tob + 3, v_tob + 2, v_tob + 1))
            faces.append((v_tob + 4, v_tob + 5, v_tob + 6, v_tob + 7))
            for _ in range(6): face_mats.append(3)
            
            v_foul = len(verts)
            fd = 0.08
            fy = tb_y + tb_d/2 + fd/2
            for dx, dy, dz in [(-tb_w/2, fy - fd/2, 0.02), (tb_w/2, fy - fd/2, 0.02), 
                               (tb_w/2, fy + fd/2, 0.02), (-tb_w/2, fy + fd/2, 0.02),
                               (-tb_w/2, fy - fd/2, 0.032), (tb_w/2, fy - fd/2, 0.032), 
                               (tb_w/2, fy + fd/2, 0.032), (-tb_w/2, fy + fd/2, 0.032)]:
                verts.append((x + offset_x + dx, dy, z + dz))
            faces.append((v_foul + 0, v_foul + 1, v_foul + 5, v_foul + 4))
            faces.append((v_foul + 1, v_foul + 2, v_foul + 6, v_foul + 5))
            faces.append((v_foul + 2, v_foul + 3, v_foul + 7, v_foul + 6))
            faces.append((v_foul + 3, v_foul + 0, v_foul + 4, v_foul + 7))
            faces.append((v_foul + 0, v_foul + 3, v_foul + 2, v_foul + 1))
            faces.append((v_foul + 4, v_foul + 5, v_foul + 6, v_foul + 7))
            for _ in range(6): face_mats.append(4)

    # South boards (jumping Southwards into the South pit)
    for offset_x in [-0.61, 0.61]:
        for dist in takeoff_distances:
            tb_y = y_start_run + dist
            add_box_local(x + offset_x, tb_y, z + 0.018, tb_w + 0.04, tb_d + 0.12, 0.024, 1)
            
            v_tob = len(verts)
            for dx, dy, dz in [(-tb_w/2, tb_y - tb_d/2, 0.02), (tb_w/2, tb_y - tb_d/2, 0.02), 
                               (tb_w/2, tb_y + tb_d/2, 0.02), (-tb_w/2, tb_y + tb_d/2, 0.02),
                               (-tb_w/2, tb_y - tb_d/2, 0.03), (tb_w/2, tb_y - tb_d/2, 0.03), 
                               (tb_w/2, tb_y + tb_d/2, 0.03), (-tb_w/2, tb_y + tb_d/2, 0.03)]:
                verts.append((x + offset_x + dx, dy, z + dz))
            faces.append((v_tob + 0, v_tob + 1, v_tob + 5, v_tob + 4))
            faces.append((v_tob + 1, v_tob + 2, v_tob + 6, v_tob + 5))
            faces.append((v_tob + 2, v_tob + 3, v_tob + 7, v_tob + 6))
            faces.append((v_tob + 3, v_tob + 0, v_tob + 4, v_tob + 7))
            faces.append((v_tob + 0, v_tob + 3, v_tob + 2, v_tob + 1))
            faces.append((v_tob + 4, v_tob + 5, v_tob + 6, v_tob + 7))
            for _ in range(6): face_mats.append(3)
            
            v_foul = len(verts)
            fd = 0.08
            # Foul board is on the pit side, which is South for South boards
            fy = tb_y - tb_d/2 - fd/2
            for dx, dy, dz in [(-tb_w/2, fy - fd/2, 0.02), (tb_w/2, fy - fd/2, 0.02), 
                               (tb_w/2, fy + fd/2, 0.02), (-tb_w/2, fy + fd/2, 0.02),
                               (-tb_w/2, fy - fd/2, 0.032), (tb_w/2, fy - fd/2, 0.032), 
                               (tb_w/2, fy + fd/2, 0.032), (-tb_w/2, fy + fd/2, 0.032)]:
                verts.append((x + offset_x + dx, dy, z + dz))
            faces.append((v_foul + 0, v_foul + 1, v_foul + 5, v_foul + 4))
            faces.append((v_foul + 1, v_foul + 2, v_foul + 6, v_foul + 5))
            faces.append((v_foul + 2, v_foul + 3, v_foul + 7, v_foul + 6))
            faces.append((v_foul + 3, v_foul + 0, v_foul + 4, v_foul + 7))
            faces.append((v_foul + 0, v_foul + 3, v_foul + 2, v_foul + 1))
            faces.append((v_foul + 4, v_foul + 5, v_foul + 6, v_foul + 7))
            for _ in range(6): face_mats.append(4)
        
    # Double Sand Pit at both ends
    sp_w = 4.5
    # North Sand Pit
    v_pit_n = len(verts)
    for dx, dy, dz in [(-sp_w/2, y_end_run, 0), (sp_w/2, y_end_run, 0), (sp_w/2, y_end, 0), (-sp_w/2, y_end, 0),
                       (-sp_w/2, y_end_run, 0.04), (sp_w/2, y_end_run, 0.04), (sp_w/2, y_end, 0.04), (-sp_w/2, y_end, 0.04)]:
        verts.append((x + dx, dy, z + dz))
    faces.append((v_pit_n + 0, v_pit_n + 1, v_pit_n + 5, v_pit_n + 4))
    faces.append((v_pit_n + 1, v_pit_n + 2, v_pit_n + 6, v_pit_n + 5))
    faces.append((v_pit_n + 2, v_pit_n + 3, v_pit_n + 7, v_pit_n + 6))
    faces.append((v_pit_n + 3, v_pit_n + 0, v_pit_n + 4, v_pit_n + 7))
    faces.append((v_pit_n + 0, v_pit_n + 3, v_pit_n + 2, v_pit_n + 1))
    faces.append((v_pit_n + 4, v_pit_n + 5, v_pit_n + 6, v_pit_n + 7))
    for _ in range(5): face_mats.append(1)
    face_mats.append(0)
    
    # South Sand Pit
    v_pit_s = len(verts)
    for dx, dy, dz in [(-sp_w/2, y_start, 0), (sp_w/2, y_start, 0), (sp_w/2, y_start_run, 0), (-sp_w/2, y_start_run, 0),
                       (-sp_w/2, y_start, 0.04), (sp_w/2, y_start, 0.04), (sp_w/2, y_start_run, 0.04), (-sp_w/2, y_start_run, 0.04)]:
        verts.append((x + dx, dy, z + dz))
    faces.append((v_pit_s + 0, v_pit_s + 1, v_pit_s + 5, v_pit_s + 4))
    faces.append((v_pit_s + 1, v_pit_s + 2, v_pit_s + 6, v_pit_s + 5))
    faces.append((v_pit_s + 2, v_pit_s + 3, v_pit_s + 7, v_pit_s + 6))
    faces.append((v_pit_s + 3, v_pit_s + 0, v_pit_s + 4, v_pit_s + 7))
    faces.append((v_pit_s + 0, v_pit_s + 3, v_pit_s + 2, v_pit_s + 1))
    faces.append((v_pit_s + 4, v_pit_s + 5, v_pit_s + 6, v_pit_s + 7))
    for _ in range(5): face_mats.append(1)
    face_mats.append(0)
    
    # Footprint craters in sand
    for fx, fy in [(-0.8, y_end_run + 3.2), (0.8, y_end_run + 4.8), (-0.5, y_start_run - 3.2), (0.5, y_start_run - 4.8)]:
        add_sphere_ellipsoid(verts, faces, face_mats, 0, (x + fx, fy, z + 0.02), (0.18, 0.28, 0.04), rings=3, segments=4)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_sand)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_blue)
    
    mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    if mat_white:
        obj.data.materials.append(mat_white)
    else:
        obj.data.materials.append(material_concrete)
        
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red)
    else:
        obj.data.materials.append(material_blue)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_steeplechase_jump(name, x, y, z, material_water, material_wood, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    mat_concrete = bpy.data.materials.get("Stadium_Concrete")
    if not mat_concrete:
        mat_concrete = material_metal
        
    pw, pd = 3.66, 3.66
    x_min, x_max = x - pw/2, x + pw/2
    y_min, y_max = y - pd/2, y + pd/2
    
    rw = 0.1
    rx_min, rx_max = x_min - rw, x_max + rw
    ry_min, ry_max = y_min - rw, y_max + rw
    
    z_top = z
    z_deep = z - 0.70
    
    v_idx = len(verts)
    verts.append((rx_min, ry_min, z_top))
    verts.append((rx_max, ry_min, z_top))
    verts.append((rx_max, ry_max, z_top))
    verts.append((rx_min, ry_max, z_top))
    verts.append((x_min, y_min, z_top))
    verts.append((x_max, y_min, z_top))
    verts.append((x_max, y_max, z_top))
    verts.append((x_min, y_max, z_top))
    verts.append((x_min, y_min, z_deep))
    verts.append((x_max, y_min, z_deep))
    
    faces.append((v_idx + 0, v_idx + 1, v_idx + 5, v_idx + 4))
    faces.append((v_idx + 1, v_idx + 2, v_idx + 6, v_idx + 5))
    faces.append((v_idx + 2, v_idx + 3, v_idx + 7, v_idx + 6))
    faces.append((v_idx + 3, v_idx + 0, v_idx + 4, v_idx + 7))
    for _ in range(4): face_mats.append(0)
    
    faces.append((v_idx + 4, v_idx + 5, v_idx + 9, v_idx + 8))
    face_mats.append(0)
    faces.append((v_idx + 4, v_idx + 7, v_idx + 8))
    face_mats.append(0)
    faces.append((v_idx + 5, v_idx + 9, v_idx + 6))
    face_mats.append(0)
    faces.append((v_idx + 8, v_idx + 9, v_idx + 6, v_idx + 7))
    face_mats.append(0)
    
    mesh_pit = bpy.data.meshes.new(name + "_Pit_Mesh")
    obj_pit = bpy.data.objects.new(name + "_Pit", mesh_pit)
    bpy.context.collection.objects.link(obj_pit)
    mesh_pit.from_pydata(verts, [], faces)
    mesh_pit.update()
    obj_pit.data.materials.append(mat_concrete)
    
    for f_idx, m_idx in enumerate(face_mats):
        mesh_pit.polygons[f_idx].material_index = m_idx
        
    y_cross = y_min + 3.4
    verts_w = [
        (x_min, y_min, 0.0),
        (x_max, y_min, 0.0),
        (x_max, y_cross, 0.0),
        (x_min, y_cross, 0.0)
    ]
    faces_w = [(0, 1, 2, 3)]
    mesh_w = bpy.data.meshes.new(name + "_Water_Mesh")
    obj_w = bpy.data.objects.new(name + "_Water", mesh_w)
    bpy.context.collection.objects.link(obj_w)
    mesh_w.from_pydata(verts_w, [], faces_w)
    mesh_w.update()
    obj_w.data.materials.append(material_water)
    
    # Water splash rings/ripple meshes
    verts_splash = []
    faces_splash = []
    for ring_i in range(3):
        rx_c = x + (ring_i - 1) * 0.8
        ry_c = y_min + 1.2
        v_spl = len(verts_splash)
        for s in range(12):
            ang = 2 * math.pi * s / 12
            verts_splash.append((rx_c + 0.4 * math.cos(ang), ry_c + 0.4 * math.sin(ang), 0.005))
            verts_splash.append((rx_c + 0.46 * math.cos(ang), ry_c + 0.46 * math.sin(ang), 0.005))
        for s in range(12):
            ns = (s + 1) % 12
            faces_splash.append((v_spl + s * 2, v_spl + ns * 2, v_spl + ns * 2 + 1, v_spl + s * 2 + 1))
            
    mesh_spl = bpy.data.meshes.new(name + "_Water_Splash_Mesh")
    obj_spl = bpy.data.objects.new(name + "_Water_Splash", mesh_spl)
    bpy.context.collection.objects.link(obj_spl)
    mesh_spl.from_pydata(verts_splash, [], faces_splash)
    mesh_spl.update()
    obj_spl.data.materials.append(material_water)

    verts_h = []
    faces_h = []
    face_mats_h = []
    
    mat_white = bpy.data.materials.get("Hurdle_White")
    if not mat_white:
        mat_white = create_material("Hurdle_White", (0.95, 0.95, 0.95, 1.0), roughness=0.5)
    mat_black = bpy.data.materials.get("Hurdle_Black")
    if not mat_black:
        mat_black = create_material("Hurdle_Black", (0.05, 0.05, 0.05, 1.0), roughness=0.5)
        
    num_segs = 15
    seg_w = pw / num_segs
    z_h_top = z + 0.914
    z_h_bot = z_h_top - 0.12
    y_h_min = y_min - 0.06
    y_h_max = y_min + 0.06
    
    for s in range(num_segs):
        x_s_min = x_min + s * seg_w
        x_s_max = x_min + (s + 1) * seg_w
        
        idx_s = len(verts_h)
        for dx, dy, dz in [(x_s_min, y_h_min, z_h_bot), (x_s_max, y_h_min, z_h_bot),
                           (x_s_max, y_h_max, z_h_bot), (x_s_min, y_h_max, z_h_bot),
                           (x_s_min, y_h_min, z_h_top), (x_s_max, y_h_min, z_h_top),
                           (x_s_max, y_h_max, z_h_top), (x_s_min, y_h_max, z_h_top)]:
            verts_h.append((dx, dy, dz))
            
        faces_h.append((idx_s + 0, idx_s + 1, idx_s + 5, idx_s + 4))
        faces_h.append((idx_s + 1, idx_s + 2, idx_s + 6, idx_s + 5))
        faces_h.append((idx_s + 2, idx_s + 3, idx_s + 7, idx_s + 6))
        faces_h.append((idx_s + 3, idx_s + 0, idx_s + 4, idx_s + 7))
        faces_h.append((idx_s + 0, idx_s + 3, idx_s + 2, idx_s + 1))
        faces_h.append((idx_s + 4, idx_s + 5, idx_s + 6, idx_s + 7))
        
        m_idx = 0 if s % 2 == 0 else 1
        for _ in range(6):
            face_mats_h.append(m_idx)
            
    mesh_h = bpy.data.meshes.new(name + "_Hurdle_Mesh")
    obj_h = bpy.data.objects.new(name + "_Hurdle", mesh_h)
    bpy.context.collection.objects.link(obj_h)
    mesh_h.from_pydata(verts_h, [], faces_h)
    mesh_h.update()
    
    obj_h.data.materials.append(mat_white)
    obj_h.data.materials.append(mat_black)
    
    for f_idx, m_idx in enumerate(face_mats_h):
        mesh_h.polygons[f_idx].material_index = m_idx
        
    verts_anchors = []
    faces_anchors = []
    face_mats_anchors = []
    
    def add_box_anchors(bx, by, bz, lx, ly, lz, mat):
        v_off = len(verts_anchors)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts_anchors.append((bx + dx, by + dy, bz + dz))
        faces_anchors.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces_anchors.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces_anchors.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces_anchors.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces_anchors.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces_anchors.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats_anchors.append(mat)
    
    for ax in [x_min + 0.1, x_max - 0.1]:
        aw = 0.04
        idx_a = len(verts_anchors)
        for dx, dy, dz in [(-aw, -aw, z_deep), (aw, -aw, z_deep), (aw, aw, z_deep), (-aw, aw, z_deep),
                           (-aw, -aw, z_h_bot), (aw, -aw, z_h_bot), (aw, aw, z_h_bot), (-aw, aw, z_h_bot)]:
            verts_anchors.append((ax + dx, y_min + dy, dz))
            
        faces_anchors.append((idx_a + 0, idx_a + 1, idx_a + 5, idx_a + 4))
        faces_anchors.append((idx_a + 1, idx_a + 2, idx_a + 6, idx_a + 5))
        faces_anchors.append((idx_a + 2, idx_a + 3, idx_a + 7, idx_a + 6))
        faces_anchors.append((idx_a + 3, idx_a + 0, idx_a + 4, idx_a + 7))
        faces_anchors.append((idx_a + 0, idx_a + 3, idx_a + 2, idx_a + 1))
        faces_anchors.append((idx_a + 4, idx_a + 5, idx_a + 6, idx_a + 7))
        for _ in range(6): face_mats_anchors.append(0)
        
        idx_bp = len(verts_anchors)
        for dx, dy, dz in [(-0.1, -0.1, z_top), (0.1, -0.1, z_top), (0.1, 0.1, z_top), (-0.1, 0.1, z_top),
                           (-0.1, -0.1, z_top + 0.02), (0.1, -0.1, z_top + 0.02), (0.1, 0.1, z_top + 0.02), (-0.1, 0.1, z_top + 0.02)]:
            verts_anchors.append((ax + dx, y_min + dy, dz))
        faces_anchors.append((idx_bp + 0, idx_bp + 1, idx_bp + 5, idx_bp + 4))
        faces_anchors.append((idx_bp + 1, idx_bp + 2, idx_bp + 6, idx_bp + 5))
        faces_anchors.append((idx_bp + 2, idx_bp + 3, idx_bp + 7, idx_bp + 6))
        faces_anchors.append((idx_bp + 3, idx_bp + 0, idx_bp + 4, idx_bp + 7))
        faces_anchors.append((idx_bp + 0, idx_bp + 3, idx_bp + 2, idx_bp + 1))
        faces_anchors.append((idx_bp + 4, idx_bp + 5, idx_bp + 6, idx_bp + 7))
        for _ in range(6): face_mats_anchors.append(0)

        # Corner metal bracket reinforcing plates and bolts where posts meet horizontal beam
        add_box_anchors(ax, y_min, z_h_bot - 0.04, 0.16, 0.16, 0.08, 0)
        add_box_anchors(ax - 0.05, y_min - 0.09, z_h_bot - 0.04, 0.02, 0.02, 0.09, 0)
        add_box_anchors(ax + 0.05, y_min - 0.09, z_h_bot - 0.04, 0.02, 0.02, 0.09, 0)
        add_box_anchors(ax - 0.05, y_min + 0.09, z_h_bot - 0.04, 0.02, 0.02, 0.09, 0)
        add_box_anchors(ax + 0.05, y_min + 0.09, z_h_bot - 0.04, 0.02, 0.02, 0.09, 0)
        
    # Red boundary flag next to water pit
    flag_x = x_max + 0.3
    flag_y = y_min - 0.2
    add_cylinder_between_points(verts_anchors, faces_anchors, face_mats_anchors, 0, 
                                (flag_x, flag_y, z_top), 
                                (flag_x, flag_y, z_top + 1.2), 
                                0.015, steps=4)
                                
    v_flag = len(verts_anchors)
    flx, fly, flz = 0.3, 0.01, 0.2
    bx, by, bz = flag_x + flx/2, flag_y, z_top + 1.1
    for dx, dy, dz in [(-flx/2, -fly/2, -flz/2), (flx/2, -fly/2, -flz/2), (flx/2, fly/2, -flz/2), (-flx/2, fly/2, -flz/2),
                       (-flx/2, -fly/2, flz/2), (flx/2, -fly/2, flz/2), (flx/2, fly/2, flz/2), (-flx/2, fly/2, flz/2)]:
        verts_anchors.append((bx + dx, by + dy, bz + dz))
    faces_anchors.append((v_flag + 0, v_flag + 1, v_flag + 5, v_flag + 4))
    faces_anchors.append((v_flag + 1, v_flag + 2, v_flag + 6, v_flag + 5))
    faces_anchors.append((v_flag + 2, v_flag + 3, v_flag + 7, v_flag + 6))
    faces_anchors.append((v_flag + 3, v_flag + 0, v_flag + 4, v_flag + 7))
    faces_anchors.append((v_flag + 0, v_flag + 3, v_flag + 2, v_flag + 1))
    faces_anchors.append((v_flag + 4, v_flag + 5, v_flag + 6, v_flag + 7))
    for _ in range(6):
        face_mats_anchors.append(1) # Red material index

    mesh_anchors = bpy.data.meshes.new(name + "_Anchors_Mesh")
    obj_anchors = bpy.data.objects.new(name + "_Anchors", mesh_anchors)
    bpy.context.collection.objects.link(obj_anchors)
    mesh_anchors.from_pydata(verts_anchors, [], faces_anchors)
    mesh_anchors.update()
    obj_anchors.data.materials.append(material_metal) # 0
    
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj_anchors.data.materials.append(mat_red) # 1
    else:
        obj_anchors.data.materials.append(material_metal)
        
    for f_idx, m_idx in enumerate(face_mats_anchors):
        mesh_anchors.polygons[f_idx].material_index = m_idx
        
    verts_rails = []
    faces_rails = []
    face_mats_rails = []
    
    def add_cyl_local(p1, p2, r):
        add_cylinder_between_points(verts_rails, faces_rails, face_mats_rails, 0, p1, p2, r)
        
    for rx in [x_min, x_max]:
        p1_top = (rx, y_min, z_top + 0.8)
        p1_bot = (rx, y_min, z_top)
        add_cyl_local(p1_bot, p1_top, 0.025)
        
        p2_top = (rx, y_min + pd/2, z_top + 0.8)
        p2_bot = (rx, y_min + pd/2, z_top)
        add_cyl_local(p2_bot, p2_top, 0.025)
        
        p3_top = (rx, y_max, z_top + 0.8)
        p3_bot = (rx, y_max, z_top)
        add_cyl_local(p3_bot, p3_top, 0.025)
        
        add_cyl_local(p1_top, p2_top, 0.025)
        add_cyl_local(p2_top, p3_top, 0.025)
        
    grate_w = 0.08
    for gy in [y_min, y_max]:
        v_gr = len(verts_rails)
        for dx, dy, dz in [(x_min, gy - grate_w/2, z_top + 0.002), (x_max, gy - grate_w/2, z_top + 0.002),
                           (x_max, gy + grate_w/2, z_top + 0.002), (x_min, gy + grate_w/2, z_top + 0.002),
                           (x_min, gy - grate_w/2, z_top + 0.012), (x_max, gy - grate_w/2, z_top + 0.012),
                           (x_max, gy + grate_w/2, z_top + 0.012), (x_min, gy + grate_w/2, z_top + 0.012)]:
            verts_rails.append((dx, dy, dz))
        faces_rails.append((v_gr + 0, v_gr + 1, v_gr + 5, v_gr + 4))
        faces_rails.append((v_gr + 1, v_gr + 2, v_gr + 6, v_gr + 5))
        faces_rails.append((v_gr + 2, v_gr + 3, v_gr + 7, v_gr + 6))
        faces_rails.append((v_gr + 3, v_gr + 0, v_gr + 4, v_gr + 7))
        faces_rails.append((v_gr + 0, v_gr + 3, v_gr + 2, v_gr + 1))
        faces_rails.append((v_gr + 4, v_gr + 5, v_gr + 6, v_gr + 7))
        for _ in range(6): face_mats_rails.append(0)
        
    # Circular metal drain grid cover at the bottom of the concrete pit
    drain_cx = x
    drain_cy = y_min + 0.6
    drain_cz = z_deep + 0.002
    drain_r = 0.18
    v_dr = len(verts_rails)
    verts_rails.append((drain_cx, drain_cy, drain_cz)) # Center
    for s in range(12):
        ang = 2 * math.pi * s / 12
        verts_rails.append((drain_cx + drain_r * math.cos(ang), drain_cy + drain_r * math.sin(ang), drain_cz))
    for s in range(12):
        ns = (s + 1) % 12
        faces_rails.append((v_dr, v_dr + 1 + s, v_dr + 1 + ns))
        face_mats_rails.append(0)
        
    # 4 radial grid bars
    for bar in range(4):
        ang = math.pi * bar / 2
        bx1, by1 = drain_cx + drain_r * math.cos(ang), drain_cy + drain_r * math.sin(ang)
        bx2, by2 = drain_cx + drain_r * math.cos(ang + math.pi), drain_cy + drain_r * math.sin(ang + math.pi)
        add_cyl_local((bx1, by1, drain_cz), (bx2, by2, drain_cz), 0.01)
        
    mesh_rails = bpy.data.meshes.new(name + "_Rails_Mesh")
    obj_rails = bpy.data.objects.new(name + "_Rails", mesh_rails)
    bpy.context.collection.objects.link(obj_rails)
    mesh_rails.from_pydata(verts_rails, [], faces_rails)
    mesh_rails.update()
    obj_rails.data.materials.append(material_metal)
    
    for f_idx, m_idx in enumerate(face_mats_rails):
        mesh_rails.polygons[f_idx].material_index = m_idx
        
    verts_leds = []
    faces_leds = []
    
    mat_led_blue = bpy.data.materials.get("Stadium_Neon_Blue")
    if not mat_led_blue:
        mat_led_blue = create_material("Stadium_Neon_Blue", (0.0, 0.5, 1.0, 1.0), roughness=0.1, emissive=5.0)
        
    for rx, wall_nx in [(x_min + 0.02, 1.0), (x_max - 0.02, -1.0)]:
        for k in range(4):
            y_pos = y_min + 0.5 + k * (pd - 1.0) / 3
            frac = (y_pos - y_min) / pd
            z_floor_y = z_deep + frac * (z_top - z_deep)
            z_pos = z_floor_y + 0.15
            
            idx_l = len(verts_leds)
            lr = 0.03
            for dx, dy, dz in [(0, -lr, -lr), (wall_nx * lr, -lr, -lr), (wall_nx * lr, lr, -lr), (0, lr, -lr),
                               (0, -lr, lr), (wall_nx * lr, -lr, lr), (wall_nx * lr, lr, lr), (0, lr, lr)]:
                verts_leds.append((rx + dx, y_pos + dy, z_pos + dz))
                
            faces_leds.append((idx_l + 0, idx_l + 1, idx_l + 5, idx_l + 4))
            faces_leds.append((idx_l + 1, idx_l + 2, idx_l + 6, idx_l + 5))
            faces_leds.append((idx_l + 2, idx_l + 3, idx_l + 7, idx_l + 6))
            faces_leds.append((idx_l + 3, idx_l + 0, idx_l + 4, idx_l + 7))
            faces_leds.append((idx_l + 0, idx_l + 3, idx_l + 2, idx_l + 1))
            faces_leds.append((idx_l + 4, idx_l + 5, idx_l + 6, idx_l + 7))
            
    mesh_leds = bpy.data.meshes.new(name + "_LEDs_Mesh")
    obj_leds = bpy.data.objects.new(name + "_LEDs", mesh_leds)
    bpy.context.collection.objects.link(obj_leds)
    mesh_leds.from_pydata(verts_leds, [], faces_leds)
    mesh_leds.update()
    obj_leds.data.materials.append(mat_led_blue)
    
    # Emissive red/green status LED lights on the hurdle posts
    verts_status = []
    faces_status = []
    face_mats_status = []
    
    def add_box_status(bx, by, bz, lx, ly, lz, mat):
        v_off = len(verts_status)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts_status.append((bx + dx, by + dy, bz + dz))
        faces_status.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces_status.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces_status.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces_status.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces_status.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces_status.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats_status.append(mat)
        
    mat_led_g = bpy.data.materials.get("Wavelight_Green")
    mat_led_r = bpy.data.materials.get("Wavelight_Red")
    if not mat_led_g:
        mat_led_g = material_metal
    if not mat_led_r:
        mat_led_r = material_metal

    for ax in [x_min + 0.1, x_max - 0.1]:
        # Red LED lens on the front side (y_min - 0.05)
        add_box_status(ax, y_min - 0.05, z_top + 0.6, 0.03, 0.015, 0.03, 0)
        # Green LED lens on the front side (y_min - 0.05)
        add_box_status(ax, y_min - 0.05, z_top + 0.5, 0.03, 0.015, 0.03, 1)
        
    mesh_status = bpy.data.meshes.new(name + "_StatusLEDs_Mesh")
    obj_status = bpy.data.objects.new(name + "_StatusLEDs", mesh_status)
    bpy.context.collection.objects.link(obj_status)
    mesh_status.from_pydata(verts_status, [], faces_status)
    mesh_status.update()
    obj_status.data.materials.append(mat_led_r)
    obj_status.data.materials.append(mat_led_g)
    for f_idx, m_idx in enumerate(face_mats_status):
        mesh_status.polygons[f_idx].material_index = m_idx
    
    return obj_pit

def get_rectangle_point(angle, w, h):
    angle = angle % (2 * math.pi)
    cos_a = math.cos(angle)
    sin_a = math.sin(angle)
    if abs(cos_a) < 1e-6:
        return 0.0, h if sin_a > 0 else -h
    if abs(sin_a) < 1e-6:
        return w if cos_a > 0 else -w, 0.0
    t_x = (w if cos_a > 0 else -w) / cos_a
    t_y = (h if sin_a > 0 else -h) / sin_a
    t = min(t_x, t_y)
    return t * cos_a, t * sin_a

def create_running_track_and_infield(name, material_track, material_grass, material_lines, material_curb, mat_led_g, mat_led_r, mat_led_b, water_jump_x=31.0, water_jump_y=-52.0):
    # This function creates:
    # 1. The stadium running track surface (from rx=36.5, ry=78.695 to rx=47.48, ry=89.675)
    # 2. Concentric lane markings (9 white lines) with hurdles chute extensions
    # 3. The grass infield turf (rectangle 73.0m x 84.39m)
    # 4. Tartan D-zones (two semicircles at the ends of radius 36.5m)
    # 5. Throwing sector lines and distance arcs (javelin, discus, shot put)
    # 6. Inner plastic curb with 120 pacing LEDs
    
    rx_in, ry_in = 36.5, 78.695
    rx_out, ry_out = 48.0, 90.195
    z_floor = 0.05
    steps = 128
    
    # 1. Track Surface Mesh + D-Zones + Hurdles Chute extensions
    verts_track = []
    faces_track = []
    
    # Outer stadium track loop
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx_in, ry_in)
        px_out, py_out = get_stadium_point(angle, rx_out, ry_out)
        
        verts_track.append((px_in, py_in, z_floor))
        verts_track.append((px_out, py_out, z_floor))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 2
        next_offset = next_j * 2
        faces_track.append((offset, next_offset, next_offset + 1, offset + 1))
        
    # North D-Zone semicircle (centered at (0, 42.195), radius 36.5)
    offset_nd = len(verts_track)
    verts_track.append((0.0, 42.195, z_floor)) # center
    for j in range(65):
        angle = math.pi * j / 64
        verts_track.append((36.5 * math.cos(angle), 42.195 + 36.5 * math.sin(angle), z_floor))
        
    for j in range(64):
        faces_track.append((offset_nd, offset_nd + 1 + j, offset_nd + 2 + j))
        
    # South D-Zone semicircle (centered at (0, -42.195), radius 36.5)
    offset_sd = len(verts_track)
    verts_track.append((0.0, -42.195, z_floor)) # center
    for j in range(65):
        angle = math.pi + math.pi * j / 64
        verts_track.append((36.5 * math.cos(angle), -42.195 + 36.5 * math.sin(angle), z_floor))
        
    for j in range(64):
        faces_track.append((offset_sd, offset_sd + 1 + j, offset_sd + 2 + j))
        
    # Hurdles Chute Extensions (North-West and South-West on West straight)
    # North extension: x from -48.0 to -36.5, y from 42.195 to 60.0
    idx_nw = len(verts_track)
    verts_track.append((-48.0, 42.195, z_floor))
    verts_track.append((-36.5, 42.195, z_floor))
    verts_track.append((-36.5, 60.0, z_floor))
    verts_track.append((-48.0, 60.0, z_floor))
    faces_track.append((idx_nw, idx_nw + 1, idx_nw + 2, idx_nw + 3))
    
    # South extension: x from -48.0 to -36.5, y from -42.195 to -60.0
    idx_sw = len(verts_track)
    verts_track.append((-48.0, -42.195, z_floor))
    verts_track.append((-36.5, -42.195, z_floor))
    verts_track.append((-36.5, -60.0, z_floor))
    verts_track.append((-48.0, -60.0, z_floor))
    faces_track.append((idx_sw, idx_sw + 1, idx_sw + 2, idx_sw + 3))
    
    mesh_track = bpy.data.meshes.new(name + "_Track_Mesh")
    obj_track = bpy.data.objects.new(name + "_Track", mesh_track)
    bpy.context.collection.objects.link(obj_track)
    mesh_track.from_pydata(verts_track, [], faces_track)
    mesh_track.update()
    obj_track.data.materials.append(material_track)
    
    # Cut the water jump pit from the tartan using boolean modifier
    try:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(water_jump_x, water_jump_y, z_floor))
        cutter = bpy.context.active_object
        cutter.name = "Tartan_Cutter_Pit"
        cutter.scale = (3.66, 3.66, 2.0)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

        bool_mod = obj_track.modifiers.new(name="Cut_Pit", type='BOOLEAN')
        bool_mod.object = cutter
        bool_mod.operation = 'DIFFERENCE'

        bpy.context.view_layer.objects.active = obj_track
        bpy.ops.object.modifier_apply(modifier="Cut_Pit")
        bpy.data.objects.remove(cutter, do_unlink=True)
    except Exception as e:
        print(f"Warning: could not cut water jump pit from tartan: {e}")
        
    # 2. Infield Grass Mesh (Rectangle 73.0m x 84.39m)
    verts_grass = [
        (-36.5, -42.195, z_floor),
        (36.5, -42.195, z_floor),
        (36.5, 42.195, z_floor),
        (-36.5, 42.195, z_floor)
    ]
    faces_grass = [(0, 1, 2, 3)]
    
    mesh_grass = bpy.data.meshes.new(name + "_Grass_Mesh")
    obj_grass = bpy.data.objects.new(name + "_Grass", mesh_grass)
    bpy.context.collection.objects.link(obj_grass)
    mesh_grass.from_pydata(verts_grass, [], faces_grass)
    mesh_grass.update()
    obj_grass.data.materials.append(material_grass)
    
    # 2b. Outer Concrete Apron (from rx=48.0 to 53.0)
    mat_concrete = bpy.data.materials.get("Stadium_Concrete")
    if not mat_concrete:
        mat_concrete = material_grass
        
    verts_apron = []
    faces_apron = []
    rx_apron_in, ry_apron_in = 48.0, 90.195
    rx_apron_out, ry_apron_out = 53.0, 95.195
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx_apron_in, ry_apron_in)
        px_out, py_out = get_stadium_point(angle, rx_apron_out, ry_apron_out)
        verts_apron.append((px_in, py_in, z_floor))
        verts_apron.append((px_out, py_out, z_floor))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 2
        next_offset = next_j * 2
        faces_apron.append((offset, next_offset, next_offset + 1, offset + 1))
        
    # North West apron extension (next to North hurdles chute)
    idx_ap_nw = len(verts_apron)
    verts_apron.append((-53.0, 42.195, z_floor))
    verts_apron.append((-48.0, 42.195, z_floor))
    verts_apron.append((-48.0, 60.0, z_floor))
    verts_apron.append((-53.0, 60.0, z_floor))
    faces_apron.append((idx_ap_nw, idx_ap_nw + 1, idx_ap_nw + 2, idx_ap_nw + 3))
    
    # South West apron extension (next to South hurdles chute)
    idx_ap_sw = len(verts_apron)
    verts_apron.append((-53.0, -42.195, z_floor))
    verts_apron.append((-48.0, -42.195, z_floor))
    verts_apron.append((-48.0, -60.0, z_floor))
    verts_apron.append((-53.0, -60.0, z_floor))
    faces_apron.append((idx_ap_sw, idx_ap_sw + 1, idx_ap_sw + 2, idx_ap_sw + 3))
    
    mesh_apron = bpy.data.meshes.new(name + "_Apron_Mesh")
    obj_apron = bpy.data.objects.new(name + "_Apron", mesh_apron)
    bpy.context.collection.objects.link(obj_apron)
    mesh_apron.from_pydata(verts_apron, [], faces_apron)
    mesh_apron.update()
    obj_apron.data.materials.append(mat_concrete)
    
    # 3. Lane Lines Mesh
    verts_lines = []
    faces_lines = []
    line_w = 0.05
    z_line = 0.052
    
    def add_line_segment_local(p1, p2, w, z):
        dx = p2[0] - p1[0]
        dy = p2[1] - p1[1]
        len_d = math.hypot(dx, dy)
        if len_d > 0:
            nx = -dy / len_d * (w / 2)
            ny = dx / len_d * (w / 2)
            idx = len(verts_lines)
            verts_lines.append((p1[0] - nx, p1[1] - ny, z))
            verts_lines.append((p1[0] + nx, p1[1] + ny, z))
            verts_lines.append((p2[0] + nx, p2[1] + ny, z))
            verts_lines.append((p2[0] - nx, p2[1] - ny, z))
            faces_lines.append((idx, idx + 1, idx + 2, idx + 3))
            
    for i in range(9):
        r_cx = 36.5 + i * 1.22
        r_cy = 78.695 + i * 1.22
        offset = len(verts_lines)
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            px, py = get_stadium_point(angle, r_cx, r_cy)
            
            p1_x, p1_y = get_stadium_point(angle - 0.005, r_cx, r_cy)
            p2_x, p2_y = get_stadium_point(angle + 0.005, r_cx, r_cy)
            tx_raw = p2_x - p1_x
            ty_raw = p2_y - p1_y
            t_len = math.hypot(tx_raw, ty_raw)
            tx = tx_raw / t_len if t_len > 0 else 0.0
            ty = ty_raw / t_len if t_len > 0 else 1.0
            nx = ty
            ny = -tx
            
            rx1 = px - line_w / 2 * nx
            ry1 = py - line_w / 2 * ny
            rx2 = px + line_w / 2 * nx
            ry2 = py + line_w / 2 * ny
            
            verts_lines.append((rx1, ry1, z_line))
            verts_lines.append((rx2, ry2, z_line))
            
        for j in range(steps):
            next_j = (j + 1) % steps
            o = offset + j * 2
            no = offset + next_j * 2
            faces_lines.append((o, no, no + 1, o + 1))
            
        # Hurdles Chute Extensions (straight line segments on the West side)
        x_i = -36.5 - i * 1.22
        add_line_segment_local((x_i, 42.195), (x_i, 60.0), line_w, z_line)
        add_line_segment_local((x_i, -42.195), (x_i, -60.0), line_w, z_line)
        
    mesh_lines = bpy.data.meshes.new(name + "_Lines_Mesh")
    obj_lines = bpy.data.objects.new(name + "_Lines", mesh_lines)
    bpy.context.collection.objects.link(obj_lines)
    mesh_lines.from_pydata(verts_lines, [], faces_lines)
    mesh_lines.update()
    obj_lines.data.materials.append(material_lines)
    
    # 3b. Outer Blue Boundary Line (at rx = 47.48, ry = 89.675)
    verts_blue = []
    faces_blue = []
    blue_w = 0.12 # 12cm wide blue line
    z_blue = 0.053 # slightly higher to prevent overlapping
    
    r_cx = 47.48
    r_cy = 89.675
    offset_b = len(verts_blue)
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, r_cx, r_cy)
        
        p1_x, p1_y = get_stadium_point(angle - 0.005, r_cx, r_cy)
        p2_x, p2_y = get_stadium_point(angle + 0.005, r_cx, r_cy)
        tx_raw = p2_x - p1_x
        ty_raw = p2_y - p1_y
        t_len = math.hypot(tx_raw, ty_raw)
        tx = tx_raw / t_len if t_len > 0 else 0.0
        ty = ty_raw / t_len if t_len > 0 else 1.0
        nx = ty
        ny = -tx
        
        rx1 = px - blue_w / 2 * nx
        ry1 = py - blue_w / 2 * ny
        rx2 = px + blue_w / 2 * nx
        ry2 = py + blue_w / 2 * ny
        
        verts_blue.append((rx1, ry1, z_blue))
        verts_blue.append((rx2, ry2, z_blue))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        o = offset_b + j * 2
        no = offset_b + next_j * 2
        faces_blue.append((o, no, no + 1, o + 1))
        
    # Hurdles Chute Extensions for Blue Line on West side (at x = -47.48)
    def add_blue_line_segment(p1, p2, w, z):
        dx = p2[0] - p1[0]
        dy = p2[1] - p1[1]
        len_d = math.hypot(dx, dy)
        if len_d > 0:
            nx = -dy / len_d * (w / 2)
            ny = dx / len_d * (w / 2)
            idx = len(verts_blue)
            verts_blue.append((p1[0] - nx, p1[1] - ny, z))
            verts_blue.append((p1[0] + nx, p1[1] + ny, z))
            verts_blue.append((p2[0] + nx, p2[1] + ny, z))
            verts_blue.append((p2[0] - nx, p2[1] - ny, z))
            faces_blue.append((idx, idx + 1, idx + 2, idx + 3))
            
    add_blue_line_segment((-47.48, 42.195), (-47.48, 60.0), blue_w, z_blue)
    add_blue_line_segment((-47.48, -42.195), (-47.48, -60.0), blue_w, z_blue)
    
    mesh_blue = bpy.data.meshes.new(name + "_Blue_Line_Mesh")
    obj_blue = bpy.data.objects.new(name + "_Blue_Line", mesh_blue)
    bpy.context.collection.objects.link(obj_blue)
    mesh_blue.from_pydata(verts_blue, [], faces_blue)
    mesh_blue.update()
    
    mat_stadium_blue = bpy.data.materials.get("Stadium_Blue")
    if mat_stadium_blue:
        obj_blue.data.materials.append(mat_stadium_blue)
    
    # 4. Throwing Sectors and Markings (Javelin, Discus, Shot Put)
    verts_sec = []
    faces_sec = []
    
    def add_arc_local(center, radius, start_ang, end_ang, w, z, arc_steps=32):
        idx_start = len(verts_sec)
        for s in range(arc_steps + 1):
            angle = start_ang + (end_ang - start_ang) * s / arc_steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            r1 = radius - w/2
            r2 = radius + w/2
            verts_sec.append((center[0] + r1 * cos_a, center[1] + r1 * sin_a, z))
            verts_sec.append((center[0] + r2 * cos_a, center[1] + r2 * sin_a, z))
            
        for s in range(arc_steps):
            o = idx_start + s * 2
            no = idx_start + (s + 1) * 2
            faces_sec.append((o, no, no + 1, o + 1))
            
    def add_line_segment_sec(p1, p2, w, z):
        dx = p2[0] - p1[0]
        dy = p2[1] - p1[1]
        len_d = math.hypot(dx, dy)
        if len_d > 0:
            nx = -dy / len_d * (w / 2)
            ny = dx / len_d * (w / 2)
            idx = len(verts_sec)
            verts_sec.append((p1[0] - nx, p1[1] - ny, z))
            verts_sec.append((p1[0] + nx, p1[1] + ny, z))
            verts_sec.append((p2[0] + nx, p2[1] + ny, z))
            verts_sec.append((p2[0] - nx, p2[1] - ny, z))
            faces_sec.append((idx, idx + 1, idx + 2, idx + 3))

    # JAVELIN SECTOR (North D-Zone, runway centered at x = -10.0, throwing South, center of arc at (-10.0, 50.195))
    add_line_segment_sec((-12.0, 50.195), (-12.0, 75.0), 0.05, z_line)
    add_line_segment_sec((-8.0, 50.195), (-8.0, 75.0), 0.05, z_line)
    add_arc_local((-10.0, 50.195), 8.0, math.radians(-104.48), math.radians(-75.52), 0.07, z_line)
    
    p_left_start = (-10.0 + 8.0 * math.cos(math.radians(-104.48)), 50.195 + 8.0 * math.sin(math.radians(-104.48)))
    p_left_end = (-10.0 + 60.0 * math.cos(math.radians(-104.48)), 50.195 + 60.0 * math.sin(math.radians(-104.48)))
    add_line_segment_sec(p_left_start, p_left_end, 0.05, z_line)
    
    p_right_start = (-10.0 + 8.0 * math.cos(math.radians(-75.52)), 50.195 + 8.0 * math.sin(math.radians(-75.52)))
    p_right_end = (-10.0 + 60.0 * math.cos(math.radians(-75.52)), 50.195 + 60.0 * math.sin(math.radians(-75.52)))
    add_line_segment_sec(p_right_start, p_right_end, 0.05, z_line)
    
    for dist in [30.0, 40.0, 50.0, 60.0]:
        add_arc_local((-10.0, 50.195), dist, math.radians(-104.48), math.radians(-75.52), 0.05, z_line)
        
    # DISCUS / HAMMER SECTOR (South D-Zone, circle at (-15.0, -55.0), throwing North-East (75 deg))
    add_arc_local((-15.0, -55.0), 1.25, 0.0, 2*math.pi, 0.06, z_line, arc_steps=64)
    
    p_disc_left_start = (-15.0 + 1.25 * math.cos(math.radians(75 - 17.46)), -55.0 + 1.25 * math.sin(math.radians(75 - 17.46)))
    p_disc_left_end = (-15.0 + 65.0 * math.cos(math.radians(75 - 17.46)), -55.0 + 65.0 * math.sin(math.radians(75 - 17.46)))
    add_line_segment_sec(p_disc_left_start, p_disc_left_end, 0.05, z_line)
    
    p_disc_right_start = (-15.0 + 1.25 * math.cos(math.radians(75 + 17.46)), -55.0 + 1.25 * math.sin(math.radians(75 + 17.46)))
    p_disc_right_end = (-15.0 + 65.0 * math.cos(math.radians(75 + 17.46)), -55.0 + 65.0 * math.sin(math.radians(75 + 17.46)))
    add_line_segment_sec(p_disc_right_start, p_disc_right_end, 0.05, z_line)
    
    for dist in [30.0, 40.0, 50.0, 60.0]:
        add_arc_local((-15.0, -55.0), dist, math.radians(75 - 17.46), math.radians(75 + 17.46), 0.05, z_line)
        
    # SHOT PUT SECTOR (North D-Zone, circle at (-22.0, 44.0), throwing South (-90 deg))
    add_arc_local((-22.0, 44.0), 1.067, 0.0, 2*math.pi, 0.06, z_line, arc_steps=64)
    add_arc_local((-22.0, 44.0), 1.067, math.radians(-107.46), math.radians(-72.54), 0.12, z_line + 0.002, arc_steps=16)
    
    p_shot_left_start = (-22.0 + 1.067 * math.cos(math.radians(-107.46)), 44.0 + 1.067 * math.sin(math.radians(-107.46)))
    p_shot_left_end = (-22.0 + 25.0 * math.cos(math.radians(-107.46)), 44.0 + 25.0 * math.sin(math.radians(-107.46)))
    add_line_segment_sec(p_shot_left_start, p_shot_left_end, 0.05, z_line)
    
    p_shot_right_start = (-22.0 + 1.067 * math.cos(math.radians(-72.54)), 44.0 + 1.067 * math.sin(math.radians(-72.54)))
    p_shot_right_end = (-22.0 + 25.0 * math.cos(math.radians(-72.54)), 44.0 + 25.0 * math.sin(math.radians(-72.54)))
    add_line_segment_sec(p_shot_right_start, p_shot_right_end, 0.05, z_line)
    
    for dist in [10.0, 15.0, 20.0, 25.0]:
        add_arc_local((-22.0, 44.0), dist, math.radians(-107.46), math.radians(-72.54), 0.05, z_line)

    mesh_sec = bpy.data.meshes.new(name + "_Sectors_Mesh")
    obj_sec = bpy.data.objects.new(name + "_Sectors", mesh_sec)
    bpy.context.collection.objects.link(obj_sec)
    mesh_sec.from_pydata(verts_sec, [], faces_sec)
    mesh_sec.update()
    obj_sec.data.materials.append(material_lines)
    
    # Throwing circles concrete pads and metal rims
    mat_concrete_circ = bpy.data.materials.get("Stadium_Concrete")
    mat_metal_circ = bpy.data.materials.get("Stadium_Metal")
    
    def create_throwing_circle(c_name, center, radius, material_concrete, material_metal, stop_board_angle=None):
        c_verts = []
        c_faces = []
        c_face_mats = []
        
        # 1. Concrete pad
        c_steps = 32
        cx, cy = center
        z_base = z_floor
        z_pad = z_floor + 0.005
        
        v_pad = len(c_verts)
        c_verts.append((cx, cy, z_base))
        c_verts.append((cx, cy, z_pad))
        for s in range(c_steps):
            ang = 2 * math.pi * s / c_steps
            cos_a = math.cos(ang)
            sin_a = math.sin(ang)
            c_verts.append((cx + radius * cos_a, cy + radius * sin_a, z_base))
            c_verts.append((cx + radius * cos_a, cy + radius * sin_a, z_pad))
            
        for s in range(c_steps):
            ns = (s + 1) % c_steps
            c_faces.append((v_pad + 1, v_pad + 2 + 2*s + 1, v_pad + 2 + 2*ns + 1))
            c_face_mats.append(0)
            c_faces.append((v_pad + 2 + 2*s, v_pad + 2 + 2*ns, v_pad + 2 + 2*ns + 1, v_pad + 2 + 2*s + 1))
            c_face_mats.append(0)
            
        # 2. Metal rim
        rim_in = radius
        rim_out = radius + 0.02
        rim_h = 0.02
        v_rim = len(c_verts)
        for s in range(c_steps):
            ang = 2 * math.pi * s / c_steps
            cos_a = math.cos(ang)
            sin_a = math.sin(ang)
            c_verts.append((cx + rim_in * cos_a, cy + rim_in * sin_a, z_pad))
            c_verts.append((cx + rim_out * cos_a, cy + rim_out * sin_a, z_pad))
            c_verts.append((cx + rim_in * cos_a, cy + rim_in * sin_a, z_pad + rim_h))
            c_verts.append((cx + rim_out * cos_a, cy + rim_out * sin_a, z_pad + rim_h))
            
        for s in range(c_steps):
            ns = (s + 1) % c_steps
            off = v_rim + s * 4
            noff = v_rim + ns * 4
            c_faces.append((off + 1, noff + 1, noff + 3, off + 3))
            c_face_mats.append(1)
            c_faces.append((off + 0, off + 2, noff + 2, noff + 0))
            c_face_mats.append(1)
            c_faces.append((off + 2, noff + 2, noff + 3, off + 3))
            c_face_mats.append(1)
            
        # 3. Stop board (for shot put)
        if stop_board_angle is not None:
            sb_w = 0.112
            sb_h = 0.10
            sb_span = math.radians(65.0)
            start_ang = stop_board_angle - sb_span / 2
            end_ang = stop_board_angle + sb_span / 2
            sb_steps = 16
            
            v_sb = len(c_verts)
            for s in range(sb_steps + 1):
                ang = start_ang + (end_ang - start_ang) * s / sb_steps
                cos_a = math.cos(ang)
                sin_a = math.sin(ang)
                r_in = radius
                r_out = radius + sb_w
                c_verts.append((cx + r_in * cos_a, cy + r_in * sin_a, z_pad))
                c_verts.append((cx + r_out * cos_a, cy + r_out * sin_a, z_pad))
                c_verts.append((cx + r_in * cos_a, cy + r_in * sin_a, z_pad + sb_h))
                c_verts.append((cx + r_out * cos_a, cy + r_out * sin_a, z_pad + sb_h))
                
            for s in range(sb_steps):
                off = v_sb + s * 4
                noff = v_sb + (s + 1) * 4
                c_faces.append((off + 1, noff + 1, noff + 3, off + 3))
                c_face_mats.append(2)
                c_faces.append((off + 0, off + 2, noff + 2, noff + 0))
                c_face_mats.append(2)
                c_faces.append((off + 2, noff + 2, noff + 3, off + 3))
                c_face_mats.append(2)
                
            c_faces.append((v_sb, v_sb + 1, v_sb + 3, v_sb + 2))
            c_face_mats.append(2)
            v_end = v_sb + sb_steps * 4
            c_faces.append((v_end, v_end + 2, v_end + 3, v_end + 1))
            c_face_mats.append(2)
            
        c_mesh = bpy.data.meshes.new(c_name + "_Mesh")
        c_obj = bpy.data.objects.new(c_name, c_mesh)
        bpy.context.collection.objects.link(c_obj)
        c_mesh.from_pydata(c_verts, [], c_faces)
        c_mesh.update()
        
        c_obj.data.materials.append(material_concrete)
        c_obj.data.materials.append(material_metal)
        if stop_board_angle is not None:
            c_obj.data.materials.append(material_metal)
            mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
            if mat_white:
                c_obj.data.materials[2] = mat_white
                
        for f_idx, mat_idx in enumerate(c_face_mats):
            c_mesh.polygons[f_idx].material_index = mat_idx
        return c_obj

    # Removed duplicate discus circle
    # Removed duplicate shotput circle

    # 5. Inner Plastic Curb (runs along rx=36.5, ry=78.695 stadium shape)
    rx_curb_in, ry_curb_in = 36.5, 78.695
    rx_curb_out, ry_curb_out = 36.58, 78.775
    z_c_min = 0.05
    z_c_max = 0.11
    
    verts_curb = []
    faces_curb = []
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px_in, py_in = get_stadium_point(angle, rx_curb_in, ry_curb_in)
        px_out, py_out = get_stadium_point(angle, rx_curb_out, ry_curb_out)
        verts_curb.append((px_in, py_in, z_c_min))
        verts_curb.append((px_out, py_out, z_c_min))
        verts_curb.append((px_in, py_in, z_c_max))
        verts_curb.append((px_out, py_out, z_c_max))
        
    for j in range(steps):
        next_j = (j + 1) % steps
        offset = j * 4
        next_offset = next_j * 4
        faces_curb.append((offset + 1, next_offset + 1, next_offset + 3, offset + 3))
        faces_curb.append((offset + 0, offset + 2, next_offset + 2, next_offset + 0))
        faces_curb.append((offset + 2, next_offset + 2, next_offset + 3, offset + 3))
        faces_curb.append((offset + 0, next_offset + 0, next_offset + 1, offset + 1))
        
    mesh_curb = bpy.data.meshes.new(name + "_Curb_Mesh")
    obj_curb = bpy.data.objects.new(name + "_Curb", mesh_curb)
    bpy.context.collection.objects.link(obj_curb)
    mesh_curb.from_pydata(verts_curb, [], faces_curb)
    mesh_curb.update()
    obj_curb.data.materials.append(material_curb)
    
    # 6. Wavelight Pacing LEDs (120 caps, alternating green, red, blue)
    verts_led = []
    faces_led = []
    face_mats_led = []
    
    num_leds = 120
    dw = 0.03
    dd = 0.01
    dh = 0.008
    
    for i in range(num_leds):
        angle = 2 * math.pi * i / num_leds
        cx, cy = get_stadium_point(angle, 36.54, 78.735)
        cz = z_c_max
        
        p1_x, p1_y = get_stadium_point(angle - 0.005, 36.54, 78.735)
        p2_x, p2_y = get_stadium_point(angle + 0.005, 36.54, 78.735)
        tx_raw = p2_x - p1_x
        ty_raw = p2_y - p1_y
        t_len = math.hypot(tx_raw, ty_raw)
        ux = tx_raw / t_len if t_len > 0 else 0.0
        uy = ty_raw / t_len if t_len > 0 else 1.0
        nx = uy
        ny = -ux
        
        idx_led = len(verts_led)
        for dx, dy, dz in [(-dw, -dd, 0), (dw, -dd, 0), (dw, dd, 0), (-dw, dd, 0),
                           (-dw, -dd, dh), (dw, -dd, dh), (dw, dd, dh), (-dw, dd, dh)]:
            vx = cx + dx * ux + dy * nx
            vy = cy + dx * uy + dy * ny
            vz = cz + dz
            verts_led.append((vx, vy, vz))
            
        faces_led.append((idx_led + 0, idx_led + 1, idx_led + 5, idx_led + 4))
        faces_led.append((idx_led + 1, idx_led + 2, idx_led + 6, idx_led + 5))
        faces_led.append((idx_led + 2, idx_led + 3, idx_led + 7, idx_led + 6))
        faces_led.append((idx_led + 3, idx_led + 0, idx_led + 4, idx_led + 7))
        faces_led.append((idx_led + 0, idx_led + 3, idx_led + 2, idx_led + 1))
        faces_led.append((idx_led + 4, idx_led + 5, idx_led + 6, idx_led + 7))
        
        mat_idx = i % 3
        for _ in range(6):
            face_mats_led.append(mat_idx)
            
    mesh_led = bpy.data.meshes.new(name + "_LEDs_Mesh")
    obj_led = bpy.data.objects.new(name + "_LEDs", mesh_led)
    bpy.context.collection.objects.link(obj_led)
    mesh_led.from_pydata(verts_led, [], faces_led)
    mesh_led.update()
    
    obj_led.data.materials.append(mat_led_g)
    obj_led.data.materials.append(mat_led_r)
    obj_led.data.materials.append(mat_led_b)
    
    for f_idx, m_idx in enumerate(face_mats_led):
        mesh_led.polygons[f_idx].material_index = m_idx
        
    # 7. Trackside Drainage Grates (Phase 6)
    verts_grate = []
    faces_grate = []
    
    mat_metal_grate = bpy.data.materials.get("Stadium_Metal")
    if not mat_metal_grate:
        mat_metal_grate = material_curb
        
    grate_steps = 128
    r_in = 36.59
    r_out = 36.71
    z_grate = 0.052
    
    for j in range(grate_steps):
        angle = 2 * math.pi * j / grate_steps
        next_angle = 2 * math.pi * (j + 1) / grate_steps
        
        p_in_1_x, p_in_1_y = get_stadium_point(angle, r_in, 78.785)
        p_in_2_x, p_in_2_y = get_stadium_point(next_angle, r_in, 78.785)
        
        p_out_1_x, p_out_1_y = get_stadium_point(angle, r_out, 78.895)
        p_out_2_x, p_out_2_y = get_stadium_point(next_angle, r_out, 78.895)
        
        v_idx = len(verts_grate)
        p_in_w1_x, p_in_w1_y = get_stadium_point(angle, r_in + 0.015, 78.80)
        p_in_w2_x, p_in_w2_y = get_stadium_point(next_angle, r_in + 0.015, 78.80)
        
        verts_grate.extend([
            (p_in_1_x, p_in_1_y, z_grate), (p_in_w1_x, p_in_w1_y, z_grate),
            (p_in_2_x, p_in_2_y, z_grate), (p_in_w2_x, p_in_w2_y, z_grate),
            (p_in_1_x, p_in_1_y, z_grate + 0.01), (p_in_w1_x, p_in_w1_y, z_grate + 0.01),
            (p_in_2_x, p_in_2_y, z_grate + 0.01), (p_in_w2_x, p_in_w2_y, z_grate + 0.01)
        ])
        faces_grate.extend([
            (v_idx+0, v_idx+1, v_idx+3, v_idx+2),
            (v_idx+4, v_idx+6, v_idx+7, v_idx+5),
            (v_idx+0, v_idx+2, v_idx+6, v_idx+4),
            (v_idx+1, v_idx+5, v_idx+7, v_idx+3)
        ])
        
        v_idx2 = len(verts_grate)
        p_out_w1_x, p_out_w1_y = get_stadium_point(angle, r_out - 0.015, 78.88)
        p_out_w2_x, p_out_w2_y = get_stadium_point(next_angle, r_out - 0.015, 78.88)
        
        verts_grate.extend([
            (p_out_w1_x, p_out_w1_y, z_grate), (p_out_1_x, p_out_1_y, z_grate),
            (p_out_w2_x, p_out_w2_y, z_grate), (p_out_2_x, p_out_2_y, z_grate),
            (p_out_w1_x, p_out_w1_y, z_grate + 0.01), (p_out_1_x, p_out_1_y, z_grate + 0.01),
            (p_out_w2_x, p_out_w2_y, z_grate + 0.01), (p_out_2_x, p_out_2_y, z_grate + 0.01)
        ])
        faces_grate.extend([
            (v_idx2+0, v_idx2+1, v_idx2+3, v_idx2+2),
            (v_idx2+4, v_idx2+6, v_idx2+7, v_idx2+5),
            (v_idx2+0, v_idx2+2, v_idx2+6, v_idx2+4),
            (v_idx2+1, v_idx2+5, v_idx2+7, v_idx2+3)
        ])
        
        for r in range(3):
            frac = (r + 0.5) / 3
            ang_r = angle + (next_angle - angle) * frac
            
            p_c1_x, p_c1_y = get_stadium_point(ang_r, r_in + 0.015, 78.80)
            p_c2_x, p_c2_y = get_stadium_point(ang_r, r_out - 0.015, 78.88)
            
            add_cylinder_between_points(verts_grate, faces_grate, [], 0,
                                         (p_c1_x, p_c1_y, z_grate + 0.005),
                                         (p_c2_x, p_c2_y, z_grate + 0.005),
                                         0.008, steps=4)
                                         
    mesh_grate = bpy.data.meshes.new(name + "_DrainageGrate_Mesh")
    obj_grate = bpy.data.objects.new(name + "_DrainageGrate", mesh_grate)
    bpy.context.collection.objects.link(obj_grate)
    mesh_grate.from_pydata(verts_grate, [], faces_grate)
    mesh_grate.update()
    obj_grate.data.materials.append(mat_metal_grate)

    # 8. Retractable Infield Sprinklers (Phase 6)
    verts_sprinklers = []
    faces_sprinklers = []
    
    sprinkler_positions = [
        (15.0, 20.0), (-15.0, 20.0), (15.0, -20.0), (-15.0, -20.0),
        (25.0, 40.0), (-25.0, 40.0), (25.0, -40.0), (-25.0, -40.0)
    ]
    
    for sx, sy in sprinkler_positions:
        sz = 0.05
        add_cylinder_between_points(verts_sprinklers, faces_sprinklers, [], 0,
                                     (sx, sy, sz), (sx, sy, sz + 0.03), 0.08, steps=6)
        add_cylinder_between_points(verts_sprinklers, faces_sprinklers, [], 0,
                                     (sx, sy, sz + 0.03), (sx, sy, sz + 0.08), 0.03, steps=4)
                                     
    mesh_sprinklers = bpy.data.meshes.new(name + "_Sprinklers_Mesh")
    obj_sprinklers = bpy.data.objects.new(name + "_Sprinklers", mesh_sprinklers)
    bpy.context.collection.objects.link(obj_sprinklers)
    mesh_sprinklers.from_pydata(verts_sprinklers, [], faces_sprinklers)
    mesh_sprinklers.update()
    obj_sprinklers.data.materials.append(mat_metal_grate)
        
    return obj_track

def create_entrance_portal(name, x, y, z, material_concrete, material_metal, material_light, material_red_light, material_blue, material_orange):
    verts = []
    faces = []
    face_mats = []
    
    # 3D rotation helper
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            px, py, pz = dx, dy, dz
            if rx != 0.0:
                py, pz = py * cos_x - pz * sin_x, py * sin_x + pz * cos_x
            if ry != 0.0:
                px, pz = px * cos_y + pz * sin_y, -px * sin_y + pz * cos_y
            if rz != 0.0:
                px, py = px * cos_z - py * sin_z, px * sin_z + py * cos_z
            verts.append((x + bx + px, y + by + py, z + bz + pz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6):
            face_mats.append(mat_idx)

    w, t, h = 3.6, 0.4, 3.0
    
    # Left post
    for dx, dy, dz in [(-w/2, -t/2, 0), (-w/2 + 0.3, -t/2, 0), (-w/2 + 0.3, t/2, 0), (-w/2, t/2, 0),
                       (-w/2, -t/2, h), (-w/2 + 0.3, -t/2, h), (-w/2 + 0.3, t/2, h), (-w/2, t/2, h)]:
        verts.append((x + dx, y + dy, z + dz))
    # Right post
    for dx, dy, dz in [(w/2 - 0.3, -t/2, 0), (w/2, -t/2, 0), (w/2, t/2, 0), (w/2 - 0.3, t/2, 0),
                       (w/2 - 0.3, -t/2, h), (w/2, -t/2, h), (w/2, t/2, h), (w/2 - 0.3, t/2, h)]:
        verts.append((x + dx, y + dy, z + dz))
    # Top beam
    for dx, dy, dz in [(-w/2, -t/2, h), (w/2, -t/2, h), (w/2, t/2, h), (-w/2, t/2, h),
                       (-w/2, -t/2, h + 0.3), (w/2, -t/2, h + 0.3), (w/2, t/2, h + 0.3), (-w/2, t/2, h + 0.3)]:
        verts.append((x + dx, y + dy, z + dz))
        
    for offset in [0, 8, 16]:
        faces.append((offset + 0, offset + 1, offset + 5, offset + 4))
        faces.append((offset + 1, offset + 2, offset + 6, offset + 5))
        faces.append((offset + 2, offset + 3, offset + 7, offset + 6))
        faces.append((offset + 3, offset + 0, offset + 4, offset + 7))
        faces.append((offset + 0, offset + 3, offset + 2, offset + 1))
        faces.append((offset + 4, offset + 5, offset + 6, offset + 7))
        for _ in range(6): face_mats.append(0) # metal is index 0
        
    v_led = len(verts)
    lt = -t/2 - 0.01
    lw = 0.05
    
    verts.append((-w/2 + 0.35, lt, 0))
    verts.append((-w/2 + 0.35, lt, h - 0.05))
    verts.append(( w/2 - 0.35, lt, h - 0.05))
    verts.append(( w/2 - 0.35, lt, 0))
    verts.append((-w/2 + 0.35 + lw, lt, 0))
    verts.append((-w/2 + 0.35 + lw, lt, h - 0.05 - lw))
    verts.append(( w/2 - 0.35 - lw, lt, h - 0.05 - lw))
    verts.append(( w/2 - 0.35 - lw, lt, 0))
    
    faces.append((v_led + 0, v_led + 4, v_led + 5, v_led + 1))
    faces.append((v_led + 1, v_led + 5, v_led + 6, v_led + 2))
    faces.append((v_led + 2, v_led + 6, v_led + 7, v_led + 3))
    for _ in range(3): face_mats.append(1) # light is index 1

    # --- Concrete Tunnel Vault Corridor ---
    # Concrete left wall
    add_box_local(-1.95, 6.0, 1.5, 0.3, 12.0, 3.0, 2)
    # Concrete right wall
    add_box_local(1.95, 6.0, 1.5, 0.3, 12.0, 3.0, 2)
    # Concrete ceiling slab
    add_box_local(0.0, 6.0, 3.15, 4.2, 12.0, 0.3, 2)
    
    # Concrete ribs (arches)
    for dy_val in [0.0, 3.0, 6.0, 9.0, 12.0]:
        add_box_local(-1.75, dy_val, 1.5, 0.1, 0.4, 3.0, 2)
        add_box_local(1.75, dy_val, 1.5, 0.1, 0.4, 3.0, 2)
        add_box_local(0.0, dy_val, 2.95, 3.6, 0.4, 0.1, 2)
        
    # Ceiling LED strips (White at left, Red at right)
    add_box_local(-0.8, 6.0, 2.88, 0.06, 12.0, 0.04, 1) # White light is index 1
    add_box_local(0.8, 6.0, 2.88, 0.06, 12.0, 0.04, 3) # Red light is index 3
    
    # Metal safety handrails flanking both walls
    add_box_local(-1.7, 6.0, 1.0, 0.04, 12.0, 0.04, 0) # Metal is index 0
    add_box_local(1.7, 6.0, 1.0, 0.04, 12.0, 0.04, 0)
    for dy_val in [0.0, 3.0, 6.0, 9.0, 12.0]:
        add_box_local(-1.75, dy_val, 0.5, 0.03, 0.03, 1.0, 0)
        add_box_local(1.75, dy_val, 0.5, 0.03, 0.03, 1.0, 0)
        
    # Sponsorship boards
    for idx, dy_val in enumerate([1.5, 4.5, 7.5, 10.5]):
        mat_s = 4 if idx % 2 == 0 else 5 # blue = 4, orange = 5
        # Left wall sponsor boards
        add_box_local(-1.79, dy_val, 1.8, 0.02, 2.0, 0.8, 0) # black metal backing
        add_box_local(-1.77, dy_val, 1.8, 0.02, 1.9, 0.7, mat_s) # color board
        # Right wall sponsor boards
        add_box_local(1.79, dy_val, 1.8, 0.02, 2.0, 0.8, 0)
        add_box_local(1.77, dy_val, 1.8, 0.02, 1.9, 0.7, mat_s)
    
    # Phase 11: Security Checkpoint Guard Booth & Boom Barrier
    # Guard booth base (index 2 - concrete)
    add_box_local(4.0, -1.0, 0.05, 1.4, 1.4, 0.1, 2)
    # 4 Corner pillars (index 0 - metal)
    for px_b in [-0.6, 0.6]:
        for py_b in [-0.6, 0.6]:
            add_box_local(4.0 + px_b, -1.0 + py_b, 1.25, 0.15, 0.15, 2.3, 0)
    # Glass windows (index 1 - light/translucent)
    add_box_local(4.0, -1.6, 1.25, 1.0, 0.02, 1.5, 1)
    add_box_local(4.0, -0.4, 1.25, 1.0, 0.02, 1.5, 1)
    add_box_local(3.4, -1.0, 1.25, 0.02, 1.0, 1.5, 1)
    add_box_local(4.6, -1.0, 1.25, 0.02, 1.0, 1.5, 1)
    # Booth roof cap (index 0 - metal)
    add_box_local(4.0, -1.0, 2.5, 1.5, 1.5, 0.2, 0)
    
    # Boom barrier gate base cabinet (index 5 - orange)
    add_box_local(2.4, -1.0, 0.5, 0.4, 0.4, 1.0, 5)
    # Barrier arm pivot (index 0 - metal)
    add_box_local(2.15, -1.0, 0.85, 0.12, 0.2, 0.2, 0)
    # Long red barrier arm (index 3 - red light)
    add_box_local(0.8, -1.0, 0.85, 2.6, 0.06, 0.12, 3)
    # White warning stripes (index 1 - white light)
    for offset_x in [1.8, 1.0, 0.2]:
        add_box_local(offset_x, -1.0, 0.85, 0.35, 0.08, 0.14, 1)

    # Phase 13: Pathway Safety Retractable Bollards (Entrance checkpoint)
    for bx in [-2.2, -3.2]:
        # Ground metal sleeve (index 2 - concrete/heavy metal frame)
        add_box_local(bx, -1.0, 0.02, 0.32, 0.32, 0.04, 2)
        # Steel pillar post (index 0 - metal)
        add_box_local(bx, -1.0, 0.45, 0.2, 0.2, 0.9, 0)
        # Red warning band (index 3 - red light)
        add_box_local(bx, -1.0, 0.82, 0.22, 0.22, 0.08, 3)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_red_light)
    obj.data.materials.append(material_blue)
    obj.data.materials.append(material_orange)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_rail_camera(name, x, y_start, y_end, z, material_metal):
    verts = []
    faces = []
    
    rw = 0.03
    rh = 0.03
    for rx in [x - 0.1, x + 0.1]:
        v_rail = len(verts)
        for dx, dy, dz in [(-rw/2, y_start, 0), (rw/2, y_start, 0), (rw/2, y_end, 0), (-rw/2, y_end, 0),
                           (-rw/2, y_start, rh), (rw/2, y_start, rh), (rw/2, y_end, rh), (-rw/2, y_end, rh)]:
            verts.append((rx + dx, dy, z + dz))
        faces.append((v_rail + 0, v_rail + 1, v_rail + 5, v_rail + 4))
        faces.append((v_rail + 1, v_rail + 2, v_rail + 6, v_rail + 5))
        faces.append((v_rail + 2, v_rail + 3, v_rail + 7, v_rail + 6))
        faces.append((v_rail + 3, v_rail + 0, v_rail + 4, v_rail + 7))
        faces.append((v_rail + 0, v_rail + 3, v_rail + 2, v_rail + 1))
        faces.append((v_rail + 4, v_rail + 5, v_rail + 6, v_rail + 7))
        
    v_cart = len(verts)
    cw, cd, ch = 0.35, 0.45, 0.25
    cy = 0.0
    cz = z + rh
    for dx, dy, dz in [(-cw/2, cy - cd/2, 0), (cw/2, cy - cd/2, 0), (cw/2, cy + cd/2, 0), (-cw/2, cy + cd/2, 0),
                       (-cw/2, cy - cd/2, ch), (cw/2, cy - cd/2, ch), (cw/2, cy + cd/2, ch), (-cw/2, cy + cd/2, ch)]:
        verts.append((x + dx, dy, cz + dz))
    faces.append((v_cart + 0, v_cart + 1, v_cart + 5, v_cart + 4))
    faces.append((v_cart + 1, v_cart + 2, v_cart + 6, v_cart + 5))
    faces.append((v_cart + 2, v_cart + 3, v_cart + 7, v_cart + 6))
    faces.append((v_cart + 3, v_cart + 0, v_cart + 4, v_cart + 7))
    faces.append((v_cart + 0, v_cart + 3, v_cart + 2, v_cart + 1))
    faces.append((v_cart + 4, v_cart + 5, v_cart + 6, v_cart + 7))
    
    v_lens = len(verts)
    lw, ld, lh = 0.12, 0.25, 0.12
    ly = cy
    lz = cz + ch
    for dx, dy, dz in [(-lw/2, ly - ld/2, 0), (lw/2, ly - ld/2, 0), (lw/2, ly + ld/2, 0), (-lw/2, ly + ld/2, 0),
                       (-lw/2, ly - ld/2, lh), (lw/2, ly - ld/2, lh), (lw/2, ly + ld/2, lh), (-lw/2, ly + ld/2, lh)]:
        verts.append((x + dx, dy, lz + dz))
    faces.append((v_lens + 0, v_lens + 1, v_lens + 5, v_lens + 4))
    faces.append((v_lens + 1, v_lens + 2, v_lens + 6, v_lens + 5))
    faces.append((v_lens + 2, v_lens + 3, v_lens + 7, v_lens + 6))
    faces.append((v_lens + 3, v_lens + 0, v_lens + 4, v_lens + 7))
    faces.append((v_lens + 0, v_lens + 3, v_lens + 2, v_lens + 1))
    faces.append((v_lens + 4, v_lens + 5, v_lens + 6, v_lens + 7))
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    return obj

def create_camera_cranes(name, jibs, material_metal):
    verts = []
    faces = []
    
    for jx, jy, jz in jibs:
        v_base = len(verts)
        bw, bd, bh = 0.8, 0.8, 0.3
        for dx, dy, dz in [(-bw/2, -bd/2, 0), (bw/2, -bd/2, 0), (bw/2, bd/2, 0), (-bw/2, bd/2, 0),
                           (-bw/2, -bd/2, bh), (bw/2, -bd/2, bh), (bw/2, bd/2, bh), (-bw/2, bd/2, bh)]:
            verts.append((jx + dx, jy + dy, jz + dz))
        faces.append((v_base + 0, v_base + 1, v_base + 5, v_base + 4))
        faces.append((v_base + 1, v_base + 2, v_base + 6, v_base + 5))
        faces.append((v_base + 2, v_base + 3, v_base + 7, v_base + 6))
        faces.append((v_base + 3, v_base + 0, v_base + 4, v_base + 7))
        faces.append((v_base + 0, v_base + 3, v_base + 2, v_base + 1))
        faces.append((v_base + 4, v_base + 5, v_base + 6, v_base + 7))
        
        angle = math.atan2(-jy, -jx)
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        v_arm = len(verts)
        arm_l = 4.5
        arm_w, arm_d = 0.1, 0.1
        
        ex = jx + arm_l * 0.866 * cos_a
        ey = jy + arm_l * 0.866 * sin_a
        ez = jz + bh + arm_l * 0.5
        
        dx = ex - jx
        dy = ey - jy
        dz_a = ez - (jz + bh)
        length = math.sqrt(dx*dx + dy*dy + dz_a*dz_a)
        
        ux = dx / length
        uy = dy / length
        uz = dz_a / length
        
        up_x, up_y, up_z = 0.0, 0.0, 1.0
        rx_c = up_y * uz - up_z * uy
        ry_c = up_z * ux - up_x * uz
        rz_c = up_x * uy - up_y * ux
        len_r = math.sqrt(rx_c**2 + ry_c**2 + rz_c**2)
        rx_c /= len_r
        ry_c /= len_r
        rz_c /= len_r
        
        nx = uy * rz_c - uz * ry_c
        ny = uz * rx_c - ux * rz_c
        nz = ux * ry_c - uy * rx_c
        
        w, d = arm_w, arm_d
        verts.append((jx - w/2*rx_c - d/2*nx, jy - w/2*ry_c - d/2*ny, jz + bh - w/2*rz_c - d/2*nz))
        verts.append((jx + w/2*rx_c - d/2*nx, jy + w/2*ry_c - d/2*ny, jz + bh + w/2*rz_c - d/2*nz))
        verts.append((jx + w/2*rx_c + d/2*nx, jy + w/2*ry_c + d/2*ny, jz + bh + w/2*rz_c + d/2*nz))
        verts.append((jx - w/2*rx_c + d/2*nx, jy - w/2*ry_c + d/2*ny, jz + bh - w/2*rz_c + d/2*nz))
        verts.append((ex - w/2*rx_c - d/2*nx, ey - w/2*ry_c - d/2*ny, ez - w/2*rz_c - d/2*nz))
        verts.append((ex + w/2*rx_c - d/2*nx, ey + w/2*ry_c - d/2*ny, ez + w/2*rz_c - d/2*nz))
        verts.append((ex + w/2*rx_c + d/2*nx, ey + w/2*ry_c + d/2*ny, ez + w/2*rz_c + d/2*nz))
        verts.append((ex - w/2*rx_c + d/2*nx, ey - w/2*ry_c + d/2*ny, ez - w/2*rz_c + d/2*nz))
        
        faces.append((v_arm + 0, v_arm + 1, v_arm + 5, v_arm + 4))
        faces.append((v_arm + 1, v_arm + 2, v_arm + 6, v_arm + 5))
        faces.append((v_arm + 2, v_arm + 3, v_arm + 7, v_arm + 6))
        faces.append((v_arm + 3, v_arm + 0, v_arm + 4, v_arm + 7))
        faces.append((v_arm + 0, v_arm + 3, v_arm + 2, v_arm + 1))
        faces.append((v_arm + 4, v_arm + 5, v_arm + 6, v_arm + 7))
        
        v_cam = len(verts)
        cw, cd, ch = 0.3, 0.4, 0.25
        for dx_c, dy_c, dz_c in [(-cw/2, -cd/2, -ch/2), (cw/2, -cd/2, -ch/2), (cw/2, cd/2, -ch/2), (-cw/2, cd/2, -ch/2),
                                 (-cw/2, -cd/2, ch/2), (cw/2, -cd/2, ch/2), (cw/2, cd/2, ch/2), (-cw/2, cd/2, ch/2)]:
            verts.append((ex + dx_c, ey + dy_c, ez + dz_c))
        faces.append((v_cam + 0, v_cam + 1, v_cam + 5, v_cam + 4))
        faces.append((v_cam + 1, v_cam + 2, v_cam + 6, v_cam + 5))
        faces.append((v_cam + 2, v_cam + 3, v_cam + 7, v_cam + 6))
        faces.append((v_cam + 3, v_cam + 0, v_cam + 4, v_cam + 7))
        faces.append((v_cam + 0, v_cam + 3, v_cam + 2, v_cam + 1))
        faces.append((v_cam + 4, v_cam + 5, v_cam + 6, v_cam + 7))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    return obj

def create_microphones(name, mic_list, material_metal):
    verts = []
    faces = []
    
    for mx, my, mz in mic_list:
        v_offset = len(verts)
        sh = 0.6
        
        verts.append((mx, my, mz))
        verts.append((mx - 0.2, my - 0.1, mz))
        verts.append((mx + 0.2, my - 0.1, mz))
        verts.append((mx, my + 0.2, mz))
        verts.append((mx, my, mz + sh))
        
        faces.append((v_offset + 0, v_offset + 1, v_offset + 4))
        faces.append((v_offset + 0, v_offset + 2, v_offset + 4))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 4))
        
        angle = math.atan2(-my, -mx)
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        v_mic = len(verts)
        mw, ml = 0.05, 0.2
        verts.append((mx - mw/2*sin_a, my + mw/2*cos_a, mz + sh))
        verts.append((mx + mw/2*sin_a, my - mw/2*cos_a, mz + sh))
        verts.append((mx + mw/2*sin_a + ml*cos_a, my - mw/2*cos_a + ml*sin_a, mz + sh + 0.05))
        verts.append((mx - mw/2*sin_a + ml*cos_a, my + mw/2*cos_a + ml*sin_a, mz + sh + 0.05))
        
        faces.append((v_mic + 0, v_mic + 1, v_mic + 2, v_mic + 3))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    return obj

def create_spectator_banners(name, flag_materials, count=24):
    verts = []
    faces = []
    face_mats = []
    
    for b_i in range(count):
        angle = 2 * math.pi * b_i / count
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        use_tier3 = b_i % 2 == 0
        rx = 57.5 if use_tier3 else 45.8
        ry = 74.5 if use_tier3 else 62.8
        z = 16.0 if use_tier3 else 9.0
        
        cx = rx * cos_a
        cy = ry * sin_a
        tx = -sin_a
        ty = cos_a
        
        v_offset = len(verts)
        bw, bh = 1.8, 1.2
        
        verts.append((cx - bw/2*tx, cy - bw/2*ty, z - bh))
        verts.append((cx + bw/2*tx, cy + bw/2*ty, z - bh))
        verts.append((cx + bw/2*tx, cy + bw/2*ty, z))
        verts.append((cx - bw/2*tx, cy - bw/2*ty, z))
        
        faces.append((v_offset + 0, v_offset + 1, v_offset + 2, v_offset + 3))
        
        mat_idx = b_i % len(flag_materials)
        face_mats.append(mat_idx)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    for mat in flag_materials:
        obj.data.materials.append(mat)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_safety_railings(name, rx, ry, z, height=1.0, material=None, steps=64):
    verts = []
    faces = []
    
    post_w = 0.04
    post_d = 0.04
    
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx, ry)
        
        p1_x, p1_y = get_stadium_point(angle - 0.005, rx, ry)
        p2_x, p2_y = get_stadium_point(angle + 0.005, rx, ry)
        tx_raw = p2_x - p1_x
        ty_raw = p2_y - p1_y
        t_len = math.hypot(tx_raw, ty_raw)
        tx = tx_raw / t_len
        ty = ty_raw / t_len
        nx = ty
        ny = -tx
        
        v_offset = len(verts)
        for dx, dy, dz in [(-post_w/2, -post_d/2, 0), (post_w/2, -post_d/2, 0), 
                           (post_w/2, post_d/2, 0), (-post_w/2, post_d/2, 0),
                           (-post_w/2, -post_d/2, height), (post_w/2, -post_d/2, height), 
                           (post_w/2, post_d/2, height), (-post_w/2, post_d/2, height)]:
            rx_val = dx * tx + dy * nx
            ry_val = dx * ty + dy * ny
            verts.append((px + rx_val, py + ry_val, z + dz))
            
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
        
        next_j = (j + 1) % steps
        next_angle = 2 * math.pi * next_j / steps
        n_px, n_py = get_stadium_point(next_angle, rx, ry)
        
        rail_thick = 0.02
        for h_f in [0.5, 0.95]:
            v_rail = len(verts)
            rz = z + height * h_f
            
            cx = (px + n_px) / 2
            cy = (py + n_py) / 2
            
            dx_r = n_px - px
            dy_r = n_py - py
            length = math.sqrt(dx_r**2 + dy_r**2)
            
            ux = dx_r / length
            uy = dy_r / length
            nx_r = -uy
            ny_r = ux
            
            verts.append((cx - length/2 * ux - rail_thick/2 * nx_r, cy - length/2 * uy - rail_thick/2 * ny_r, rz - rail_thick/2))
            verts.append((cx + length/2 * ux - rail_thick/2 * nx_r, cy + length/2 * uy - rail_thick/2 * ny_r, rz - rail_thick/2))
            verts.append((cx + length/2 * ux + rail_thick/2 * nx_r, cy + length/2 * uy + rail_thick/2 * ny_r, rz - rail_thick/2))
            verts.append((cx - length/2 * ux + rail_thick/2 * nx_r, cy - length/2 * uy + rail_thick/2 * ny_r, rz - rail_thick/2))
            
            verts.append((cx - length/2 * ux - rail_thick/2 * nx_r, cy - length/2 * uy - rail_thick/2 * ny_r, rz + rail_thick/2))
            verts.append((cx + length/2 * ux - rail_thick/2 * nx_r, cy + length/2 * uy - rail_thick/2 * ny_r, rz + rail_thick/2))
            verts.append((cx + length/2 * ux + rail_thick/2 * nx_r, cy + length/2 * uy + rail_thick/2 * ny_r, rz + rail_thick/2))
            verts.append((cx - length/2 * ux + rail_thick/2 * nx_r, cy - length/2 * uy + rail_thick/2 * ny_r, rz + rail_thick/2))
            
            faces.append((v_rail + 0, v_rail + 1, v_rail + 5, v_rail + 4))
            faces.append((v_rail + 1, v_rail + 2, v_rail + 6, v_rail + 5))
            faces.append((v_rail + 2, v_rail + 3, v_rail + 7, v_rail + 6))
            faces.append((v_rail + 3, v_rail + 0, v_rail + 4, v_rail + 7))
            faces.append((v_rail + 0, v_rail + 3, v_rail + 2, v_rail + 1))
            faces.append((v_rail + 4, v_rail + 5, v_rail + 6, v_rail + 7))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    if material:
        obj.data.materials.append(material)
    return obj

def create_official_stations(name, stations, material_wood, material_metal, material_fabric):
    verts = []
    faces = []
    face_mats = []
    
    for sx, sy, sz in stations:
        tw, td, th = 1.4, 0.7, 0.75
        v_tab = len(verts)
        for dx, dy, dz in [(-tw/2, -td/2, th - 0.04), (tw/2, -td/2, th - 0.04), (tw/2, td/2, th - 0.04), (-tw/2, td/2, th - 0.04),
                           (-tw/2, -td/2, th), (tw/2, -td/2, th), (tw/2, td/2, th), (-tw/2, td/2, th)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_tab + 0, v_tab + 1, v_tab + 5, v_tab + 4))
        faces.append((v_tab + 1, v_tab + 2, v_tab + 6, v_tab + 5))
        faces.append((v_tab + 2, v_tab + 3, v_tab + 7, v_tab + 6))
        faces.append((v_tab + 3, v_tab + 0, v_tab + 4, v_tab + 7))
        faces.append((v_tab + 0, v_tab + 3, v_tab + 2, v_tab + 1))
        faces.append((v_tab + 4, v_tab + 5, v_tab + 6, v_tab + 7))
        for _ in range(6): face_mats.append(0)
        
        for lx, ly in [(-tw/2 + 0.05, -td/2 + 0.05), (tw/2 - 0.05, -td/2 + 0.05), 
                       (tw/2 - 0.05, td/2 - 0.05), (-tw/2 + 0.05, td/2 - 0.05)]:
            v_leg = len(verts)
            lw = 0.04
            for dx, dy, dz in [(-lw/2, -lw/2, 0), (lw/2, -lw/2, 0), (lw/2, lw/2, 0), (-lw/2, lw/2, 0),
                               (-lw/2, -lw/2, th - 0.04), (lw/2, -lw/2, th - 0.04), (lw/2, lw/2, th - 0.04), (-lw/2, lw/2, th - 0.04)]:
                verts.append((sx + lx + dx, sy + ly + dy, sz + dz))
            faces.append((v_leg + 0, v_leg + 1, v_leg + 5, v_leg + 4))
            faces.append((v_leg + 1, v_leg + 2, v_leg + 6, v_leg + 5))
            faces.append((v_leg + 2, v_leg + 3, v_leg + 7, v_leg + 6))
            faces.append((v_leg + 3, v_leg + 0, v_leg + 4, v_leg + 7))
            faces.append((v_leg + 0, v_leg + 3, v_leg + 2, v_leg + 1))
            faces.append((v_leg + 4, v_leg + 5, v_leg + 6, v_leg + 7))
            for _ in range(6): face_mats.append(1)
            
        ttw, ttd, tth = 2.2, 2.2, 2.1
        for lx, ly in [(-ttw/2, -ttd/2), (ttw/2, -ttd/2), (ttw/2, ttd/2), (-ttw/2, ttd/2)]:
            v_pole = len(verts)
            pw = 0.03
            for dx, dy, dz in [(-pw/2, -pw/2, 0), (pw/2, -pw/2, 0), (pw/2, pw/2, 0), (-pw/2, pw/2, 0),
                               (-pw/2, -pw/2, tth), (pw/2, -pw/2, tth), (pw/2, pw/2, tth), (-pw/2, pw/2, tth)]:
                verts.append((sx + lx + dx, sy + ly + dy, sz + dz))
            faces.append((v_pole + 0, v_pole + 1, v_pole + 5, v_pole + 4))
            faces.append((v_pole + 1, v_pole + 2, v_pole + 6, v_pole + 5))
            faces.append((v_pole + 2, v_pole + 3, v_pole + 7, v_pole + 6))
            faces.append((v_pole + 3, v_pole + 0, v_pole + 4, v_pole + 7))
            faces.append((v_pole + 0, v_pole + 3, v_pole + 2, v_pole + 1))
            faces.append((v_pole + 4, v_pole + 5, v_pole + 6, v_pole + 7))
            for _ in range(6): face_mats.append(1)
            
        v_canopy = len(verts)
        verts.append((sx - ttw/2, sy - ttd/2, sz + tth))
        verts.append((sx + ttw/2, sy - ttd/2, sz + tth))
        verts.append((sx + ttw/2, sy + ttd/2, sz + tth))
        verts.append((sx - ttw/2, sy + ttd/2, sz + tth))
        verts.append((sx, sy, sz + tth + 0.6))
        
        faces.append((v_canopy + 0, v_canopy + 1, v_canopy + 4))
        faces.append((v_canopy + 1, v_canopy + 2, v_canopy + 4))
        faces.append((v_canopy + 2, v_canopy + 3, v_canopy + 4))
        faces.append((v_canopy + 3, v_canopy + 0, v_canopy + 4))
        faces.append((v_canopy + 3, v_canopy + 2, v_canopy + 1, v_canopy + 0))
        for _ in range(5): face_mats.append(2)
        
        for c_sign in [-1, 1]:
            v_chair = len(verts)
            cx = sx
            cy = sy + 0.45 * c_sign
            ch = 0.45
            cw = 0.4
            
            for dx, dy, dz in [(-cw/2, -cw/2, ch-0.02), (cw/2, -cw/2, ch-0.02), (cw/2, cw/2, ch-0.02), (-cw/2, cw/2, ch-0.02),
                               (-cw/2, -cw/2, ch), (cw/2, -cw/2, ch), (cw/2, cw/2, ch), (-cw/2, cw/2, ch)]:
                verts.append((cx + dx, cy + dy, sz + dz))
            faces.append((v_chair + 0, v_chair + 1, v_chair + 5, v_chair + 4))
            faces.append((v_chair + 1, v_chair + 2, v_chair + 6, v_chair + 5))
            faces.append((v_chair + 2, v_chair + 3, v_chair + 7, v_chair + 6))
            faces.append((v_chair + 3, v_chair + 0, v_chair + 4, v_chair + 7))
            faces.append((v_chair + 0, v_chair + 3, v_chair + 2, v_chair + 1))
            faces.append((v_chair + 4, v_chair + 5, v_chair + 6, v_chair + 7))
            for _ in range(6): face_mats.append(0)
            
            for lx, ly in [(-cw/2+0.03, -cw/2+0.03), (cw/2-0.03, -cw/2+0.03),
                           (cw/2-0.03, cw/2-0.03), (-cw/2+0.03, cw/2-0.03)]:
                v_cleg = len(verts)
                clw = 0.025
                for dx, dy, dz in [(-clw/2, -clw/2, 0), (clw/2, -clw/2, 0), (clw/2, clw/2, 0), (-clw/2, clw/2, 0),
                                   (-clw/2, -clw/2, ch - 0.02), (clw/2, -clw/2, ch - 0.02), (clw/2, clw/2, ch - 0.02), (-clw/2, clw/2, ch - 0.02)]:
                    verts.append((cx + lx + dx, cy + ly + dy, sz + dz))
                faces.append((v_cleg + 0, v_cleg + 1, v_cleg + 5, v_cleg + 4))
                faces.append((v_cleg + 1, v_cleg + 2, v_cleg + 6, v_cleg + 5))
                faces.append((v_cleg + 2, v_cleg + 3, v_cleg + 7, v_cleg + 6))
                faces.append((v_cleg + 3, v_cleg + 0, v_cleg + 4, v_cleg + 7))
                faces.append((v_cleg + 0, v_cleg + 3, v_cleg + 2, v_cleg + 1))
                faces.append((v_cleg + 4, v_cleg + 5, v_cleg + 6, v_cleg + 7))
                for _ in range(6): face_mats.append(1)
                
            v_back = len(verts)
            by_post = cy - cw/2 + 0.02
            for dx, dy, dz in [(-cw/2 + 0.02, by_post - 0.015, ch), (cw/2 - 0.02, by_post - 0.015, ch), 
                               (cw/2 - 0.02, by_post + 0.015, ch), (-cw/2 + 0.02, by_post + 0.015, ch),
                               (-cw/2 + 0.02, by_post - 0.015, ch + 0.45), (cw/2 - 0.02, by_post - 0.015, ch + 0.45), 
                               (cw/2 - 0.02, by_post + 0.015, ch + 0.45), (-cw/2 + 0.02, by_post + 0.015, ch + 0.45)]:
                verts.append((cx + dx, dy, sz + dz))
            faces.append((v_back + 0, v_back + 1, v_back + 5, v_back + 4))
            faces.append((v_back + 1, v_back + 2, v_back + 6, v_back + 5))
            faces.append((v_back + 2, v_back + 3, v_back + 7, v_back + 6))
            faces.append((v_back + 3, v_back + 0, v_back + 4, v_back + 7))
            faces.append((v_back + 0, v_back + 3, v_back + 2, v_back + 1))
            faces.append((v_back + 4, v_back + 5, v_back + 6, v_back + 7))
            for _ in range(6): face_mats.append(0)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_fabric)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_equipment_carts(name, carts, material_metal, material_wood, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    for cx, cy, cz in carts:
        v_base = len(verts)
        cw, cd, ch = 1.0, 0.6, 0.1
        for dx, dy, dz in [(-cw/2, -cd/2, 0), (cw/2, -cd/2, 0), (cw/2, cd/2, 0), (-cw/2, cd/2, 0),
                           (-cw/2, -cd/2, ch), (cw/2, -cd/2, ch), (cw/2, cd/2, ch), (-cw/2, cd/2, ch)]:
            verts.append((cx + dx, cy + dy, cz + dz + 0.15))
        faces.append((v_base + 0, v_base + 1, v_base + 5, v_base + 4))
        faces.append((v_base + 1, v_base + 2, v_base + 6, v_base + 5))
        faces.append((v_base + 2, v_base + 3, v_base + 7, v_base + 6))
        faces.append((v_base + 3, v_base + 0, v_base + 4, v_base + 7))
        faces.append((v_base + 0, v_base + 3, v_base + 2, v_base + 1))
        faces.append((v_base + 4, v_base + 5, v_base + 6, v_base + 7))
        for _ in range(6): face_mats.append(0)
        
        for wx, wy in [(-cw/2+0.1, -cd/2+0.1), (cw/2-0.1, -cd/2+0.1), 
                       (cw/2-0.1, cd/2-0.1), (-cw/2+0.1, cd/2-0.1)]:
            v_wheel = len(verts)
            wr = 0.075
            w_thick = 0.04
            sides = 6
            for s in range(sides):
                ang = 2 * math.pi * s / sides
                cos_s = math.cos(ang)
                sin_s = math.sin(ang)
                verts.append((cx + wx + wr*cos_s, cy + wy - w_thick/2, cz + wr*sin_s + 0.08))
                verts.append((cx + wx + wr*cos_s, cy + wy + w_thick/2, cz + wr*sin_s + 0.08))
                
            for s in range(sides):
                ns = (s + 1) % sides
                faces.append((v_wheel + 2*s, v_wheel + 2*ns, v_wheel + 2*ns+1, v_wheel + 2*s+1))
                face_mats.append(0)
            faces.append(tuple(v_wheel + 2*s+1 for s in range(sides)))
            face_mats.append(0)
            faces.append(tuple(v_wheel + 2*(sides-1-s) for s in range(sides)))
            face_mats.append(0)
            
        v_div = len(verts)
        dw, dd, dh = 0.04, 0.55, 1.2
        for dx, dy, dz in [(-dw/2, -dd/2, 0), (dw/2, -dd/2, 0), (dw/2, dd/2, 0), (-dw/2, dd/2, 0),
                           (-dw/2, -dd/2, dh), (dw/2, -dd/2, dh), (dw/2, dd/2, dh), (-dw/2, dd/2, dh)]:
            verts.append((cx + dx, cy + dy, cz + dz + 0.25))
        faces.append((v_div + 0, v_div + 1, v_div + 5, v_div + 4))
        faces.append((v_div + 1, v_div + 2, v_div + 6, v_div + 5))
        faces.append((v_div + 2, v_div + 3, v_div + 7, v_div + 6))
        faces.append((v_div + 3, v_div + 0, v_div + 4, v_div + 7))
        faces.append((v_div + 0, v_div + 3, v_div + 2, v_div + 1))
        faces.append((v_div + 4, v_div + 5, v_div + 6, v_div + 7))
        for _ in range(6): face_mats.append(0)
        
        for ji in range(4):
            v_jav = len(verts)
            jx = cx - 0.25 + ji * 0.1
            jy = cy - 0.15
            jz = cz + 0.3
            jl = 2.2
            jr = 0.015
            tilt = math.radians(15)
            c_t = math.cos(tilt)
            s_t = math.sin(tilt)
            
            sides = 5
            for s in range(sides):
                ang = 2 * math.pi * s / sides
                cos_s = math.cos(ang)
                sin_s = math.sin(ang)
                bx = -jr * sin_s
                by = jr * cos_s
                bz = 0.0
                tx = -jr * sin_s + jl * s_t
                ty = jr * cos_s
                tz = jl * c_t
                verts.append((jx + bx, jy + by, jz + bz))
                verts.append((jx + tx, jy + ty, jz + tz))
                
            for s in range(sides):
                ns = (s + 1) % sides
                faces.append((v_jav + 2*s, v_jav + 2*ns, v_jav + 2*ns + 1, v_jav + 2*s + 1))
                face_mats.append(1)
            faces.append(tuple(v_jav + 2*s+1 for s in range(sides)))
            face_mats.append(1)
            faces.append(tuple(v_jav + 2*(sides-1-s) for s in range(sides)))
            face_mats.append(1)
            
        for si in range(3):
            v_shot = len(verts)
            sx = cx + 0.25
            sy = cy - 0.15 + si * 0.15
            sz = cz + 0.32
            sr = 0.05
            for dx, dy, dz in [(-sr, -sr, -sr), (sr, -sr, -sr), (sr, sr, -sr), (-sr, sr, -sr),
                               (-sr, -sr, sr), (sr, -sr, sr), (sr, sr, sr), (-sr, sr, sr)]:
                verts.append((sx + dx, sy + dy, sz + dz))
            faces.append((v_shot + 0, v_shot + 1, v_shot + 5, v_shot + 4))
            faces.append((v_shot + 1, v_shot + 2, v_shot + 6, v_shot + 5))
            faces.append((v_shot + 2, v_shot + 3, v_shot + 7, v_shot + 6))
            faces.append((v_shot + 3, v_shot + 0, v_shot + 4, v_shot + 7))
            faces.append((v_shot + 0, v_shot + 3, v_shot + 2, v_shot + 1))
            faces.append((v_shot + 4, v_shot + 5, v_shot + 6, v_shot + 7))
            for _ in range(6): face_mats.append(2)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blue)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_wind_gauge(name, x, y, z, material_metal, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    cz = z + 1.2
    leg_coords = [
        (0.25, 0.15, -1.2),
        (-0.25, 0.15, -1.2),
        (0.0, -0.3, -1.2)
    ]
    
    for lx, ly, lz in leg_coords:
        v_leg = len(verts)
        rw = 0.02
        verts.append((x - rw/2, y - rw/2, cz))
        verts.append((x + rw/2, y - rw/2, cz))
        verts.append((x + rw/2, y + rw/2, cz))
        verts.append((x - rw/2, y + rw/2, cz))
        verts.append((x + lx - rw/2, y + ly - rw/2, cz + lz))
        verts.append((x + lx + rw/2, y + ly - rw/2, cz + lz))
        verts.append((x + lx + rw/2, y + ly + rw/2, cz + lz))
        verts.append((x + lx - rw/2, y + ly + rw/2, cz + lz))
        faces.append((v_leg + 0, v_leg + 1, v_leg + 5, v_leg + 4))
        faces.append((v_leg + 1, v_leg + 2, v_leg + 6, v_leg + 5))
        faces.append((v_leg + 2, v_leg + 3, v_leg + 7, v_leg + 6))
        faces.append((v_leg + 3, v_leg + 0, v_leg + 4, v_leg + 7))
        faces.append((v_leg + 0, v_leg + 3, v_leg + 2, v_leg + 1))
        faces.append((v_leg + 4, v_leg + 5, v_leg + 6, v_leg + 7))
        for _ in range(6): face_mats.append(0)
        
    v_box = len(verts)
    bw, bd, bh = 0.12, 0.16, 0.22
    for dx, dy, dz in [(-bw/2, -bd/2, 0), (bw/2, -bd/2, 0), (bw/2, bd/2, 0), (-bw/2, bd/2, 0),
                       (-bw/2, -bd/2, bh), (bw/2, -bd/2, bh), (bw/2, bd/2, bh), (-bw/2, bd/2, bh)]:
        verts.append((x + dx, y + dy, cz - 0.2 + dz))
    faces.append((v_box + 0, v_box + 1, v_box + 5, v_box + 4))
    faces.append((v_box + 1, v_box + 2, v_box + 6, v_box + 5))
    faces.append((v_box + 2, v_box + 3, v_box + 7, v_box + 6))
    faces.append((v_box + 3, v_box + 0, v_box + 4, v_box + 7))
    faces.append((v_box + 0, v_box + 3, v_box + 2, v_box + 1))
    faces.append((v_box + 4, v_box + 5, v_box + 6, v_box + 7))
    for _ in range(6): face_mats.append(1)
    
    v_rod = len(verts)
    rw = 0.025
    verts.append((x - rw/2, y - rw/2, cz))
    verts.append((x + rw/2, y - rw/2, cz))
    verts.append((x + rw/2, y + rw/2, cz))
    verts.append((x - rw/2, y + rw/2, cz))
    verts.append((x - rw/2, y - rw/2, cz + 0.3))
    verts.append((x + rw/2, y - rw/2, cz + 0.3))
    verts.append((x + rw/2, y + rw/2, cz + 0.3))
    verts.append((x - rw/2, y + rw/2, cz + 0.3))
    faces.append((v_rod + 0, v_rod + 1, v_rod + 5, v_rod + 4))
    faces.append((v_rod + 1, v_rod + 2, v_rod + 6, v_rod + 5))
    faces.append((v_rod + 2, v_rod + 3, v_rod + 7, v_rod + 6))
    faces.append((v_rod + 3, v_rod + 0, v_rod + 4, v_rod + 7))
    faces.append((v_rod + 0, v_rod + 3, v_rod + 2, v_rod + 1))
    faces.append((v_rod + 4, v_rod + 5, v_rod + 6, v_rod + 7))
    for _ in range(6): face_mats.append(0)
    
    v_fan = len(verts)
    fr = 0.06
    fl = 0.12
    sides = 6
    for s in range(sides):
        ang = 2 * math.pi * s / sides
        cos_s = math.cos(ang)
        sin_s = math.sin(ang)
        verts.append((x + fr*cos_s, y - fl/2, cz + 0.3 + fr*sin_s))
        verts.append((x + fr*cos_s, y + fl/2, cz + 0.3 + fr*sin_s))
        
    for s in range(sides):
        ns = (s + 1) % sides
        faces.append((v_fan + 2*s, v_fan + 2*ns, v_fan + 2*ns+1, v_fan + 2*s+1))
        face_mats.append(0)
    faces.append(tuple(v_fan + 2*s+1 for s in range(sides)))
    face_mats.append(0)
    faces.append(tuple(v_fan + 2*(sides-1-s) for s in range(sides)))
    face_mats.append(0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_blue)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_distance_markers(name, markers, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    for mx, my, mz, angle in markers:
        v_offset = len(verts)
        w = 0.4
        h = 0.3
        d = 0.25
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        
        loc_verts = [
            (-w/2, -d/2, 0), (w/2, -d/2, 0), (w/2, d/2, 0), (-w/2, d/2, 0),
            (-w/2, 0, h), (w/2, 0, h)
        ]
        
        for lv in loc_verts:
            rx_val = lv[0] * cos_a - lv[1] * sin_a
            ry_val = lv[0] * sin_a + lv[1] * cos_a
            verts.append((mx + rx_val, my + ry_val, mz + lv[2]))
            
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 4, v_offset + 5))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        
        face_mats.append(1)
        face_mats.append(0)
        face_mats.append(1)
        face_mats.append(0)
        face_mats.append(0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_ground_lights(name, count, radius_x, radius_y, z, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    for i in range(count):
        angle = 2 * math.pi * (i + 0.5) / count
        cx, cy = get_stadium_point(angle, radius_x, radius_y)
        
        p1_x, p1_y = get_stadium_point(angle - 0.005, radius_x, radius_y)
        p2_x, p2_y = get_stadium_point(angle + 0.005, radius_x, radius_y)
        tx_raw = p2_x - p1_x
        ty_raw = p2_y - p1_y
        t_len = math.hypot(tx_raw, ty_raw)
        ux = tx_raw / t_len if t_len > 0 else 0.0
        uy = ty_raw / t_len if t_len > 0 else 1.0
        nx = uy
        ny = -ux
        
        v_offset = len(verts)
        lw, ld, lh = 0.25, 0.25, 0.18
        
        loc_verts = [
            (-lw/2, -ld/2, 0), (lw/2, -ld/2, 0), (lw/2, ld/2, 0), (-lw/2, ld/2, 0),
            (-lw/2, -ld/2, lh), (lw/2, -ld/2, lh), (lw/2, ld/2, lh), (-lw/2, ld/2, lh)
        ]
        
        tilt = math.radians(30)
        c_t = math.cos(tilt)
        s_t = math.sin(tilt)
        
        for lv in loc_verts:
            ly_t = lv[1] * c_t - lv[2] * s_t
            lz_t = lv[1] * s_t + lv[2] * c_t
            rx_val = lv[0] * ux + ly_t * nx
            ry_val = lv[0] * uy + ly_t * ny
            verts.append((cx + rx_val, cy + ry_val, z + lz_t))
            
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
        for _ in range(5): face_mats.append(0)
        face_mats.append(1)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_pyro_jets(name, jets, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    for cx, cy, cz in jets:
        v_offset = len(verts)
        cr = 0.08
        ch = 0.4
        
        sides = 6
        for s in range(sides):
            ang = 2 * math.pi * s / sides
            cos_s = math.cos(ang)
            sin_s = math.sin(ang)
            verts.append((cx + cr*cos_s, cy + cr*sin_s, cz))
            verts.append((cx + cr*cos_s, cy + cr*sin_s, cz + ch))
            
        for s in range(sides):
            ns = (s + 1) % sides
            faces.append((v_offset + 2*s, v_offset + 2*ns, v_offset + 2*ns+1, v_offset + 2*s+1))
            face_mats.append(0)
        faces.append(tuple(v_offset + 2*s+1 for s in range(sides)))
        face_mats.append(0)
        faces.append(tuple(v_offset + 2*(sides-1-s) for s in range(sides)))
        face_mats.append(0)
        
        v_flame = len(verts)
        fr = 0.04
        fh = 0.35
        for s in range(sides):
            ang = 2 * math.pi * s / sides
            cos_s = math.cos(ang)
            sin_s = math.sin(ang)
            verts.append((cx + fr*cos_s, cy + fr*sin_s, cz + ch))
        verts.append((cx, cy, cz + ch + fh))
        
        for s in range(sides):
            ns = (s + 1) % sides
            faces.append((v_flame + s, v_flame + ns, v_flame + sides))
            face_mats.append(1)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_exterior_plaza(name, rx_in, ry_in, rx_out, ry_out, z, thickness, mat_concrete, mat_dark):
    verts = []
    faces = []
    face_mats = []
    steps = 128
    for ring in range(3):
        r_factor = ring / 2.0
        rx = rx_in + (rx_out - rx_in) * r_factor
        ry = ry_in + (ry_out - ry_in) * r_factor
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            px, py = get_stadium_point(angle, rx, ry)
            verts.append((px, py, z))
            verts.append((px, py, z + thickness))
            
    for ring in range(2):
        offset = ring * steps * 2
        next_ring_offset = (ring + 1) * steps * 2
        for j in range(steps):
            nj = (j + 1) % steps
            faces.append((offset + 2*j + 1, offset + 2*nj + 1, next_ring_offset + 2*nj + 1, next_ring_offset + 2*j + 1))
            faces.append((offset + 2*j, next_ring_offset + 2*j, next_ring_offset + 2*nj, offset + 2*nj))
            mat_idx = 0 if (ring + j) % 2 == 0 else 1
            face_mats.append(mat_idx)
            face_mats.append(0)
            
    for j in range(steps):
        nj = (j + 1) % steps
        faces.append((2*j, 2*nj, 2*nj+1, 2*j+1))
        face_mats.append(0)
        
    out_offset = 2 * steps * 2
    for j in range(steps):
        nj = (j + 1) % steps
        faces.append((out_offset + 2*j, out_offset + 2*j+1, out_offset + 2*nj+1, out_offset + 2*nj))
        face_mats.append(0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_dark)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_reflecting_pools(name, mat_concrete, mat_water, mat_metal, mat_light):
    verts = []
    faces = []
    face_mats = []
    positions = [(0.0, 135.0, 0.1), (0.0, -135.0, 0.1)]
    for px, py, pz in positions:
        v_offset = len(verts)
        r_pool = 7.0
        w_wall = 0.4
        h_wall = 0.4
        steps = 32
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            verts.append((px + r_pool * cos_a, py + r_pool * sin_a, pz))
            verts.append((px + r_pool * cos_a, py + r_pool * sin_a, pz + h_wall))
            verts.append((px + (r_pool - w_wall) * cos_a, py + (r_pool - w_wall) * sin_a, pz))
            verts.append((px + (r_pool - w_wall) * cos_a, py + (r_pool - w_wall) * sin_a, pz + h_wall))
            
        for j in range(steps):
            nj = (j + 1) % steps
            off = v_offset + j * 4
            noff = v_offset + nj * 4
            faces.append((off + 1, noff + 1, noff + 3, off + 3))
            face_mats.append(0)
            faces.append((off + 0, off + 1, noff + 1, noff + 0))
            face_mats.append(0)
            faces.append((off + 3, noff + 3, noff + 2, off + 2))
            face_mats.append(0)
            
        v_water = len(verts)
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            verts.append((px + (r_pool - w_wall) * cos_a, py + (r_pool - w_wall) * sin_a, pz + h_wall - 0.1))
        verts.append((px, py, pz + h_wall - 0.1))
        for j in range(steps):
            nj = (j + 1) % steps
            faces.append((v_water + j, v_water + nj, v_water + steps))
            face_mats.append(1)
            
        # Center fountain nozzle (metal) and water column
        add_cylinder_between_points(verts, faces, face_mats, 2, (px, py, pz + 0.1), (px, py, pz + 0.4), 0.12, steps=6)
        add_cylinder_between_points(verts, faces, face_mats, 1, (px, py, pz + 0.4), (px, py, pz + 2.8), 0.08, steps=5)
            
        v_nozzle = len(verts)
        r_noz = 0.4
        h_noz = 0.5
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            verts.append((px + r_noz * cos_a, py + r_noz * sin_a, pz))
            verts.append((px + r_noz * cos_a, py + r_noz * sin_a, pz + h_noz))
        verts.append((px, py, pz + h_noz))
        for j in range(steps):
            nj = (j + 1) % steps
            faces.append((v_nozzle + 2*j, v_nozzle + 2*nj, v_nozzle + 2*nj+1, v_nozzle + 2*j+1))
            face_mats.append(2)
            faces.append((v_nozzle + 2*j+1, v_nozzle + 2*nj+1, v_nozzle + steps*2))
            face_mats.append(2)
            
        v_spray = len(verts)
        r_spray = 0.2
        h_spray = 4.0
        for j in range(8):
            angle = 2 * math.pi * j / 8
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            verts.append((px + r_spray * cos_a, py + r_spray * sin_a, pz + h_noz))
        verts.append((px, py, pz + h_noz + h_spray))
        for j in range(8):
            nj = (j + 1) % 8
            faces.append((v_spray + j, v_spray + nj, v_spray + 8))
            face_mats.append(3)
            
        for ring_j in range(8):
            ang_j = 2 * math.pi * ring_j / 8
            cj = math.cos(ang_j)
            sj = math.sin(ang_j)
            v_ring_spray = len(verts)
            rx_noz = px + (r_pool - w_wall - 1.0) * cj
            ry_noz = py + (r_pool - w_wall - 1.0) * sj
            for s in range(4):
                ang_s = 2 * math.pi * s / 4
                verts.append((rx_noz + 0.05 * math.cos(ang_s), ry_noz + 0.05 * math.sin(ang_s), pz + h_wall - 0.05))
            verts.append((px + 2.0 * cj, py + 2.0 * sj, pz + 2.5))
            for s in range(4):
                ns = (s + 1) % 4
                faces.append((v_ring_spray + s, v_ring_spray + ns, v_ring_spray + 4))
                face_mats.append(3)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_water)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_ticketing_booths(name, mat_concrete, mat_glass, mat_metal):
    verts = []
    faces = []
    face_mats = []
    positions = [
        (0.0, 138.0, 0.1, 0.0),
        (95.0, 0.0, 0.1, -math.pi/2),
        (-95.0, 0.0, 0.1, math.pi/2)
    ]
    for px, py, pz, angle in positions:
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        def add_box(lx, ly, lz, sx, sy, sz, mat):
            v_offset = len(verts)
            loc_verts = [
                (-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)
            ]
            for lv in loc_verts:
                tx = sx + lv[0]
                ty = sy + lv[1]
                tz = sz + lv[2]
                rx = tx * cos_a - ty * sin_a
                ry = tx * sin_a + ty * cos_a
                verts.append((px + rx, py + ry, pz + tz))
            faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
            faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
            faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
            faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
            faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
            faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
            for _ in range(6):
                face_mats.append(mat)
                
        # Main structure
        add_box(3.6, 2.0, 3.0, 0.0, 0.0, 1.5, 0)
        add_box(1.2, 0.1, 1.2, -0.9, -1.01, 1.6, 1)
        add_box(1.2, 0.1, 1.2, 0.9, -1.01, 1.6, 1)
        add_box(4.2, 3.0, 0.2, 0.0, -0.4, 3.1, 2)
        # Solar panels (frame and glass cells)
        add_box(3.8, 2.6, 0.04, 0.0, -0.4, 3.22, 2)
        add_box(3.6, 2.4, 0.01, 0.0, -0.4, 3.25, 1)
        
        # Grid lines for solar panel realism:
        # Longitudinal grid lines
        for offset_x in [-0.9, 0.0, 0.9]:
            add_box(0.02, 2.4, 0.012, offset_x, -0.4, 3.26, 2) # metal divider
        # Transverse grid lines
        for offset_y in [-1.0, -0.5, 0.0, 0.5, 1.0]:
            add_box(3.6, 0.02, 0.012, 0.0, -0.4 + offset_y, 3.26, 2)
            
        for t_idx in range(3):
            tx_local = 2.6 + t_idx * 1.3
            add_box(0.3, 0.8, 1.0, tx_local, 0.0, 0.5, 0)
            add_box(0.1, 0.1, 1.2, tx_local, 0.0, 0.6, 2)
            add_box(0.8, 0.05, 0.05, tx_local, 0.0, 0.9, 2)
            add_box(0.05, 0.8, 0.05, tx_local, 0.0, 0.75, 2)
            add_box(0.8, 0.05, 0.05, tx_local, 0.0, 0.6, 2)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_glass)
    obj.data.materials.append(mat_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_external_stairs(name, mat_concrete, mat_wood, mat_metal, mat_glass, mat_neon):
    verts = []
    faces = []
    face_mats = []
    angles = [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]
    rx_pos, ry_pos = 83.5, 126.5
    for angle in angles:
        cx, cy = get_stadium_point(angle, rx_pos, ry_pos)
        v_pillar = len(verts)
        r_pil = 0.8
        h_pil = 16.2
        sides = 12
        for h_step in range(2):
            z_val = h_step * h_pil
            for s in range(sides):
                ang_s = 2 * math.pi * s / sides
                verts.append((cx + r_pil * math.cos(ang_s), cy + r_pil * math.sin(ang_s), z_val))
        for s in range(sides):
            ns = (s + 1) % sides
            faces.append((v_pillar + s, v_pillar + ns, v_pillar + sides + ns, v_pillar + sides + s))
            face_mats.append(0)
        faces.append(tuple(v_pillar + sides - 1 - s for s in range(sides)))
        face_mats.append(0)
        faces.append(tuple(v_pillar + sides + s for s in range(sides)))
        face_mats.append(0)
        
        num_steps = 96
        step_h = 16.0 / num_steps
        for i in range(num_steps):
            v_step = len(verts)
            ang_start = angle + (i * 1.5 * 2 * math.pi / num_steps)
            ang_end = angle + ((i + 1.5) * 1.5 * 2 * math.pi / num_steps)
            z_bottom = i * step_h
            z_top = z_bottom + 0.15
            c_s = math.cos(ang_start)
            s_s = math.sin(ang_start)
            c_e = math.cos(ang_end)
            s_e = math.sin(ang_end)
            r_in = r_pil
            r_out = 2.2
            verts.append((cx + r_in * c_s, cy + r_in * s_s, z_bottom))
            verts.append((cx + r_out * c_s, cy + r_out * s_s, z_bottom))
            verts.append((cx + r_out * c_e, cy + r_out * s_e, z_bottom))
            verts.append((cx + r_in * c_e, cy + r_in * s_e, z_bottom))
            verts.append((cx + r_in * c_s, cy + r_in * s_s, z_top))
            verts.append((cx + r_out * c_s, cy + r_out * s_s, z_top))
            verts.append((cx + r_out * c_e, cy + r_out * s_e, z_top))
            verts.append((cx + r_in * c_e, cy + r_in * s_e, z_top))
            faces.append((v_step + 0, v_step + 1, v_step + 5, v_step + 4))
            faces.append((v_step + 1, v_step + 2, v_step + 6, v_step + 5))
            faces.append((v_step + 2, v_step + 3, v_step + 7, v_step + 6))
            faces.append((v_step + 3, v_step + 0, v_step + 4, v_step + 7))
            faces.append((v_step + 0, v_step + 3, v_step + 2, v_step + 1))
            faces.append((v_step + 4, v_step + 5, v_step + 6, v_step + 7))
            for _ in range(6):
                face_mats.append(0)
                
            v_rail = len(verts)
            rw = 0.05
            rh = 1.0
            verts.append((cx + r_out * c_s - rw, cy + r_out * s_s - rw, z_top))
            verts.append((cx + r_out * c_s + rw, cy + r_out * s_s + rw, z_top))
            verts.append((cx + r_out * c_s - rw, cy + r_out * s_s - rw, z_top + rh))
            verts.append((cx + r_out * c_s + rw, cy + r_out * s_s + rw, z_top + rh))
            faces.append((v_rail + 0, v_rail + 1, v_rail + 3, v_rail + 2))
            face_mats.append(2) # metal rails
            
        # Enclose the stairwell in a futuristic glass cylinder shroud
        sh_r = 2.35
        sh_h = 16.5
        sh_sides = 16
        
        # 1. Vertical columns
        col_w = 0.04
        for s in range(sh_sides):
            ang_s = 2 * math.pi * s / sh_sides
            c_s = math.cos(ang_s)
            s_s = math.sin(ang_s)
            add_cylinder_between_points(verts, faces, face_mats, 2, 
                                        (cx + sh_r * c_s, cy + sh_r * s_s, 0.0), 
                                        (cx + sh_r * c_s, cy + sh_r * s_s, sh_h), 
                                        col_w, steps=4)
            
        # 2. Horizontal rings and neon bands
        ring_h_list = [0.0, 4.0, 8.0, 12.0, 16.0]
        for rh_val in ring_h_list:
            for s in range(sh_sides):
                ns = (s + 1) % sh_sides
                c1 = math.cos(2 * math.pi * s / sh_sides)
                s1 = math.sin(2 * math.pi * s / sh_sides)
                c2 = math.cos(2 * math.pi * ns / sh_sides)
                s2 = math.sin(2 * math.pi * ns / sh_sides)
                
                # Structural rings
                add_cylinder_between_points(verts, faces, face_mats, 2,
                                            (cx + sh_r * c1, cy + sh_r * s1, rh_val),
                                            (cx + sh_r * c2, cy + sh_r * s2, rh_val),
                                            0.03, steps=4)
                
                # Neon rings right above
                add_cylinder_between_points(verts, faces, face_mats, 4,
                                            (cx + (sh_r+0.01) * c1, cy + (sh_r+0.01) * s1, rh_val + 0.08),
                                            (cx + (sh_r+0.01) * c2, cy + (sh_r+0.01) * s2, rh_val + 0.08),
                                            0.012, steps=4)
                
        # 3. Glass Window Panels (with door openings at bottom and top)
        for r_idx in range(len(ring_h_list) - 1):
            z_low = ring_h_list[r_idx] + 0.08
            z_high = ring_h_list[r_idx + 1] - 0.08
            for s in range(sh_sides):
                mid_ang = 2 * math.pi * (s + 0.5) / sh_sides
                diff = abs(mid_ang - angle) % (2 * math.pi)
                if diff > math.pi:
                    diff = 2 * math.pi - diff
                    
                # Omit bottom panel for entrance door (facing outward)
                if z_low < 3.5 and diff < 0.6:
                    continue
                # Omit top panel for exit door (facing inward to the deck)
                if z_low > 11.5 and abs(diff - math.pi) < 0.6:
                    continue
                    
                ns = (s + 1) % sh_sides
                c1 = math.cos(2 * math.pi * s / sh_sides)
                s1 = math.sin(2 * math.pi * s / sh_sides)
                c2 = math.cos(2 * math.pi * ns / sh_sides)
                s2 = math.sin(2 * math.pi * ns / sh_sides)
                
                v_g = len(verts)
                verts.append((cx + sh_r * c1, cy + sh_r * s1, z_low))
                verts.append((cx + sh_r * c2, cy + sh_r * s2, z_low))
                verts.append((cx + sh_r * c2, cy + sh_r * s2, z_high))
                verts.append((cx + sh_r * c1, cy + sh_r * s1, z_high))
                
                faces.append((v_g + 0, v_g + 1, v_g + 2, v_g + 3))
                face_mats.append(3) # glass
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_glass)
    obj.data.materials.append(mat_neon)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_canopy_supports(name, material_metal):
    verts = []
    faces = []
    N = 72
    rx_col = 35.5
    ry_col = 52.5
    h_col_top = 16.0
    rx_truss = 58.0
    ry_truss = 75.0
    z_truss = 18.0
    cable_r = 0.05
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        rx_col_top = rx_col + 1.5
        ry_col_top = ry_col + 1.5
        x_col = rx_col_top * cos_a
        y_col = ry_col_top * sin_a
        z_col = h_col_top
        r_out = 1.0 / math.sqrt((cos_a/rx_truss)**2 + (sin_a/ry_truss)**2)
        x_truss = r_out * cos_a
        y_truss = r_out * sin_a
        z_truss_val = z_truss
        p1 = (x_col, y_col, z_col)
        p2 = (x_truss, y_truss, z_truss_val)
        dx = p2[0] - p1[0]
        dy = p2[1] - p1[1]
        dz = p2[2] - p1[2]
        length = math.sqrt(dx*dx + dy*dy + dz*dz)
        if length < 0.01:
            continue
        ux = dx / length
        uy = dy / length
        uz = dz / length
        if abs(ux) < 0.9:
            hx, hy, hz = 1.0, 0.0, 0.0
        else:
            hx, hy, hz = 0.0, 1.0, 0.0
        v1_x = uy*hz - uz*hy
        v1_y = uz*hx - ux*hz
        v1_z = ux*hy - uy*hx
        v1_len = math.sqrt(v1_x*v1_x + v1_y*v1_y + v1_z*v1_z)
        v1_x, v1_y, v1_z = v1_x/v1_len, v1_y/v1_len, v1_z/v1_len
        v2_x = uy*v1_z - uz*v1_y
        v2_y = uz*v1_x - ux*v1_z
        v2_z = ux*v1_y - uy*v1_x
        sides = 4
        v_offset = len(verts)
        for s in range(sides):
            ang = 2 * math.pi * s / sides
            cx = cable_r * math.cos(ang)
            cy = cable_r * math.sin(ang)
            ox = cx * v1_x + cy * v2_x
            oy = cx * v1_y + cy * v2_y
            oz = cx * v1_z + cy * v2_z
            verts.append((p1[0] + ox, p1[1] + oy, p1[2] + oz))
            verts.append((p2[0] + ox, p2[1] + oy, p2[2] + oz))
        for s in range(sides):
            ns = (s + 1) % sides
            faces.append((v_offset + 2*s, v_offset + 2*ns, v_offset + 2*ns+1, v_offset + 2*s+1))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    return obj

def create_flagpoles(name, material_metal, flag_materials):
    verts = []
    faces = []
    face_mats = []
    poles = [
        (-15.0, 130.0, 0.1), (-12.0, 130.0, 0.1), (-9.0, 130.0, 0.1),
        (9.0, 130.0, 0.1), (12.0, 130.0, 0.1), (15.0, 130.0, 0.1),
        (-15.0, -130.0, 0.1), (-12.0, -130.0, 0.1), (-9.0, -130.0, 0.1),
        (9.0, -130.0, 0.1), (12.0, -130.0, 0.1), (15.0, -130.0, 0.1),
    ]
    for idx, (px, py, pz) in enumerate(poles):
        v_offset = len(verts)
        sides = 6
        h_pole = 12.0
        for step in range(3):
            h_val = step * h_pole / 2.0
            r_val = 0.15 - (step * 0.05)
            for s in range(sides):
                ang = 2 * math.pi * s / sides
                verts.append((px + r_val * math.cos(ang), py + r_val * math.sin(ang), pz + h_val))
        for step in range(2):
            off = v_offset + step * sides
            noff = v_offset + (step + 1) * sides
            for s in range(sides):
                ns = (s + 1) % sides
                faces.append((off + s, off + ns, noff + ns, noff + s))
                face_mats.append(0)
        faces.append(tuple(v_offset + 2*sides + s for s in range(sides)))
        face_mats.append(0)
        
        v_flag = len(verts)
        mat_idx = idx % len(flag_materials)
        segments = 6
        h_seg = 3
        flag_w = 1.8
        flag_h = 1.8
        for row in range(h_seg + 1):
            z_val = pz + h_pole - (row * flag_h / h_seg)
            for col in range(segments + 1):
                dx = col * flag_w / segments
                wave = 0.15 * math.sin(col * 1.5)
                verts.append((px + dx, py + wave, z_val))
        for row in range(h_seg):
            for col in range(segments):
                r0 = v_flag + row * (segments + 1)
                r1 = v_flag + (row + 1) * (segments + 1)
                c0 = col
                c1 = col + 1
                faces.append((r0 + c0, r0 + c1, r1 + c1, r1 + c0))
                face_mats.append(1 + mat_idx)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    for mat in flag_materials:
        obj.data.materials.append(mat)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_plaza_greenery(name, mat_concrete, mat_greenery):
    verts = []
    faces = []
    face_mats = []
    count = 16
    rx = 90.0
    for i in range(count):
        angle = 2 * math.pi * i / count
        is_entrance = False
        for ent_ang in [0.0, math.pi/2, math.pi, 3*math.pi/2]:
            if abs(angle - ent_ang) < 0.25:
                is_entrance = True
                break
        if is_entrance:
            continue
        cx, cy = get_stadium_point(angle, rx, rx + 43.0)
        lx = 5.0
        ly = 1.6
        lz = 0.7
        rot_ang = angle + math.pi/2
        cos_r = math.cos(rot_ang)
        sin_r = math.sin(rot_ang)
        def add_planter_part(w, d, h, sz, mat_idx):
            v_offset = len(verts)
            loc_verts = [
                (-w/2, -d/2, -h/2), (w/2, -d/2, -h/2), (w/2, d/2, -h/2), (-w/2, d/2, -h/2),
                (-w/2, -d/2, h/2), (w/2, -d/2, h/2), (w/2, d/2, h/2), (-w/2, d/2, h/2)
            ]
            for lv in loc_verts:
                tx = lv[0]
                ty = lv[1]
                tz = sz + lv[2]
                rx_val = tx * cos_r - ty * sin_r
                ry_val = tx * sin_r + ty * cos_r
                verts.append((cx + rx_val, cy + ry_val, 0.1 + tz))
            faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
            faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
            faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
            faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
            faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
            faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
            for _ in range(6):
                face_mats.append(mat_idx)
        add_planter_part(lx, ly, lz, lz/2, 0)
        add_planter_part(lx - 0.2, ly - 0.2, 0.4, lz + 0.2, 1)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_greenery)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_exterior_lighting(name, mat_light):
    verts = []
    faces = []
    steps = 128
    rx1, z1 = 61.0, 4.05
    v_ring1 = len(verts)
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx1, rx1 + 43.0)
        verts.append((px, py, z1))
        verts.append((px, py, z1 + 0.1))
    for j in range(steps):
        nj = (j + 1) % steps
        faces.append((v_ring1 + 2*j, v_ring1 + 2*nj, v_ring1 + 2*nj+1, v_ring1 + 2*j+1))
        
    rx2, z2 = 70.0, 9.05
    v_ring2 = len(verts)
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx2, rx2 + 43.0)
        verts.append((px, py, z2))
        verts.append((px, py, z2 + 0.1))
    for j in range(steps):
        nj = (j + 1) % steps
        faces.append((v_ring2 + 2*j, v_ring2 + 2*nj, v_ring2 + 2*nj+1, v_ring2 + 2*j+1))
        
    rx_col = 82.5
    for j in range(72):
        angle = 2 * math.pi * j / 72
        cx, cy = get_stadium_point(angle, rx_col + 0.8, rx_col + 0.8 + 43.0)
        v_box = len(verts)
        lw, ld, lh = 0.3, 0.3, 0.15
        loc_verts = [
            (-lw/2, -ld/2, 0), (lw/2, -ld/2, 0), (lw/2, ld/2, 0), (-lw/2, ld/2, 0),
            (-lw/2, -ld/2, lh), (lw/2, -ld/2, lh), (lw/2, ld/2, lh), (-lw/2, ld/2, lh)
        ]
        for lv in loc_verts:
            verts.append((cx + lv[0], cy + lv[1], 0.1 + lv[2]))
        faces.append((v_box + 0, v_box + 1, v_box + 5, v_box + 4))
        faces.append((v_box + 1, v_box + 2, v_box + 6, v_box + 5))
        faces.append((v_box + 2, v_box + 3, v_box + 7, v_box + 6))
        faces.append((v_box + 3, v_box + 0, v_box + 4, v_box + 7))
        faces.append((v_box + 0, v_box + 3, v_box + 2, v_box + 1))
        faces.append((v_box + 4, v_box + 5, v_box + 6, v_box + 7))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_light)
    return obj

def create_security_fence(name, mat_concrete, mat_metal):
    verts = []
    faces = []
    face_mats = []
    count = 90
    rx = 85.0
    h_fence = 2.0
    for i in range(count):
        angle = 2 * math.pi * i / count
        is_entrance = False
        for ent_ang in [0.0, math.pi/2, math.pi, 3*math.pi/2]:
            diff = abs(angle - ent_ang)
            if diff > math.pi:
                diff = 2*math.pi - diff
            if diff < 0.09:
                is_entrance = True
                break
        if is_entrance:
            continue
            
        cx, cy = get_stadium_point(angle, rx, rx + 43.0)
        
        v_post = len(verts)
        pw = 0.35
        ph = 2.2
        loc_verts = [
            (-pw/2, -pw/2, 0.0), (pw/2, -pw/2, 0.0), (pw/2, pw/2, 0.0), (-pw/2, pw/2, 0.0),
            (-pw/2, -pw/2, ph), (pw/2, -pw/2, ph), (pw/2, pw/2, ph), (-pw/2, pw/2, ph)
        ]
        rot_ang = angle
        cos_r = math.cos(rot_ang)
        sin_r = math.sin(rot_ang)
        for lv in loc_verts:
            tx = lv[0]
            ty = lv[1]
            tz = lv[2]
            rx_val = tx * cos_r - ty * sin_r
            ry_val = tx * sin_r + ty * cos_r
            verts.append((cx + rx_val, cy + ry_val, 0.1 + tz))
            
        faces.append((v_post + 0, v_post + 1, v_post + 5, v_post + 4))
        faces.append((v_post + 1, v_post + 2, v_post + 6, v_post + 5))
        faces.append((v_post + 2, v_post + 3, v_post + 7, v_post + 6))
        faces.append((v_post + 3, v_post + 0, v_post + 4, v_post + 7))
        faces.append((v_post + 0, v_post + 3, v_post + 2, v_post + 1))
        faces.append((v_post + 4, v_post + 5, v_post + 6, v_post + 7))
        for _ in range(6):
            face_mats.append(0)
            
        next_i = (i + 1) % count
        next_angle = 2 * math.pi * next_i / count
        next_is_entrance = False
        for ent_ang in [0.0, math.pi/2, math.pi, 3*math.pi/2]:
            diff = abs(next_angle - ent_ang)
            if diff > math.pi:
                diff = 2*math.pi - diff
            if diff < 0.09:
                next_is_entrance = True
                break
        if not next_is_entrance:
            ncx, ncy = get_stadium_point(next_angle, rx, rx + 43.0)
            for h_bar in [0.5, 1.2, 1.9]:
                v_bar = len(verts)
                bw = 0.04
                p1 = (cx, cy, 0.1 + h_bar)
                p2 = (ncx, ncy, 0.1 + h_bar)
                dx = p2[0] - p1[0]
                dy = p2[1] - p1[1]
                dz = p2[2] - p1[2]
                length = math.sqrt(dx*dx + dy*dy + dz*dz)
                if length < 0.01:
                    continue
                ux = dx / length
                uy = dy / length
                uz = dz / length
                nx_val = -uy
                ny_val = ux
                verts.append((p1[0] - bw/2*nx_val, p1[1] - bw/2*ny_val, p1[2] - bw/2))
                verts.append((p1[0] + bw/2*nx_val, p1[1] + bw/2*ny_val, p1[2] + bw/2))
                verts.append((p1[0] + bw/2*nx_val, p1[1] + bw/2*ny_val, p1[2] + bw/2))
                verts.append((p1[0] - bw/2*nx_val, p1[1] - bw/2*ny_val, p1[2] + bw/2))
                verts.append((p2[0] - bw/2*nx_val, p2[1] - bw/2*ny_val, p2[2] - bw/2))
                verts.append((p2[0] + bw/2*nx_val, p2[1] + bw/2*ny_val, p2[2] + bw/2))
                verts.append((p2[0] + bw/2*nx_val, p2[1] + bw/2*ny_val, p2[2] + bw/2))
                verts.append((p2[0] - bw/2*nx_val, p2[1] - bw/2*ny_val, p2[2] + bw/2))
                faces.append((v_bar + 0, v_bar + 1, v_bar + 5, v_bar + 4))
                faces.append((v_bar + 1, v_bar + 2, v_bar + 6, v_bar + 5))
                faces.append((v_bar + 2, v_bar + 3, v_bar + 7, v_bar + 6))
                faces.append((v_bar + 3, v_bar + 0, v_bar + 4, v_bar + 7))
                for _ in range(4):
                    face_mats.append(1)
                    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_plaza_paths(name, mat_concrete, mat_dark):
    verts = []
    faces = []
    face_mats = []
    paths = [
        (-3.0, 3.0, 125.5, 138.0, True),
        (-3.0, 3.0, -138.0, -125.5, True),
        (82.5, 95.0, -3.0, 3.0, False),
        (-95.0, -82.5, -3.0, 3.0, False)
    ]
    for x_min, x_max, y_min, y_max, is_vertical in paths:
        v_offset = len(verts)
        z_val = 0.12
        h_val = 0.02
        nx = 6 if is_vertical else 20
        ny = 20 if is_vertical else 6
        dx = (x_max - x_min) / nx
        dy = (y_max - y_min) / ny
        for r in range(ny + 1):
            y_val = y_min + r * dy
            for c in range(nx + 1):
                x_val = x_min + c * dx
                verts.append((x_val, y_val, z_val))
                verts.append((x_val, y_val, z_val + h_val))
        for r in range(ny):
            for c in range(nx):
                r0 = v_offset + (r * (nx + 1) + c) * 2
                r1 = v_offset + ((r + 1) * (nx + 1) + c) * 2
                c0 = 0
                c1 = 2
                faces.append((r0 + c0 + 1, r0 + c1 + 1, r1 + c1 + 1, r1 + c0 + 1))
                mat_idx = 1 if (r + c) % 2 == 0 else 0
                face_mats.append(mat_idx)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_dark)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_stadium_gates(name, mat_concrete, mat_metal, mat_light):
    verts = []
    faces = []
    face_mats = []
    positions = [
        (0.0, 125.5, 0.1, 0.0, "GATE A"),
        (0.0, -125.5, 0.1, math.pi, "GATE B"),
        (82.5, 0.0, 0.1, -math.pi/2, "GATE C"),
        (-82.5, 0.0, 0.1, math.pi/2, "GATE D")
    ]
    for px, py, pz, angle, gate_name in positions:
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        def add_box(lx, ly, lz, sx, sy, sz, mat):
            v_offset = len(verts)
            loc_verts = [
                (-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)
            ]
            for lv in loc_verts:
                tx = sx + lv[0]
                ty = sy + lv[1]
                tz = sz + lv[2]
                rx = tx * cos_a - ty * sin_a
                ry = tx * sin_a + ty * cos_a
                verts.append((px + rx, py + ry, pz + tz))
            faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
            faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
            faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
            faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
            faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
            faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
            for _ in range(6):
                face_mats.append(mat)
        add_box(0.8, 1.2, 3.8, -2.0, 0.0, 1.9, 0)
        add_box(0.8, 1.2, 3.8, 2.0, 0.0, 1.9, 0)
        add_box(4.8, 1.2, 0.6, 0.0, 0.0, 3.5, 0)
        add_box(3.2, 0.1, 2.2, 0.0, 0.0, 1.1, 1)
        add_box(2.4, 0.1, 0.4, 0.0, -0.65, 3.5, 2)
        
        # Backlit Gate Letters A, B, C, D
        add_box(1.2, 0.15, 1.2, 0.0, -0.65, 4.5, 1)
        letter = gate_name.split()[-1]
        if letter == "A":
            add_box(0.12, 0.08, 0.9, -0.25, -0.73, 4.5, 2)
            add_box(0.12, 0.08, 0.9, 0.25, -0.73, 4.5, 2)
            add_box(0.62, 0.08, 0.12, 0.0, -0.73, 4.9, 2)
            add_box(0.4, 0.08, 0.12, 0.0, -0.73, 4.5, 2)
        elif letter == "B":
            add_box(0.12, 0.08, 0.9, -0.25, -0.73, 4.5, 2)
            add_box(0.5, 0.08, 0.12, 0.06, -0.73, 4.9, 2)
            add_box(0.5, 0.08, 0.12, 0.06, -0.73, 4.5, 2)
            add_box(0.5, 0.08, 0.12, 0.06, -0.73, 4.1, 2)
            add_box(0.12, 0.08, 0.4, 0.25, -0.73, 4.7, 2)
            add_box(0.12, 0.08, 0.4, 0.25, -0.73, 4.3, 2)
        elif letter == "C":
            add_box(0.12, 0.08, 0.9, -0.25, -0.73, 4.5, 2)
            add_box(0.62, 0.08, 0.12, 0.0, -0.73, 4.9, 2)
            add_box(0.62, 0.08, 0.12, 0.0, -0.73, 4.1, 2)
        elif letter == "D":
            add_box(0.12, 0.08, 0.9, -0.25, -0.73, 4.5, 2)
            add_box(0.45, 0.08, 0.12, 0.0, -0.73, 4.9, 2)
            add_box(0.45, 0.08, 0.12, 0.0, -0.73, 4.1, 2)
            add_box(0.12, 0.08, 0.72, 0.22, -0.73, 4.5, 2)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_inner_concourse(name, mat_concrete, mat_wood, mat_metal):
    verts = []
    faces = []
    face_mats = []
    steps = 128
    rx_floor = 61.0
    w_floor = 4.0
    z = 0.1
    thickness = 0.05
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        p_in_x, p_in_y = get_stadium_point(angle, rx_floor - w_floor/2, rx_floor - w_floor/2 + 43.0)
        p_out_x, p_out_y = get_stadium_point(angle, rx_floor + w_floor/2, rx_floor + w_floor/2 + 43.0)
        
        verts.append((p_in_x, p_in_y, z))
        verts.append((p_out_x, p_out_y, z))
        verts.append((p_in_x, p_in_y, z + thickness))
        verts.append((p_out_x, p_out_y, z + thickness))
        
    for j in range(steps):
        nj = (j + 1) % steps
        off = j * 4
        noff = nj * 4
        faces.append((off + 2, off + 3, noff + 3, noff + 2))
        face_mats.append(0)
        
    rx_wall = rx_floor - w_floor/2 + 0.1
    h_wall = 3.8
    v_wall = len(verts)
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx_wall, rx_wall + 43.0)
        verts.append((px, py, z))
        verts.append((px, py, z + h_wall))
        
    for j in range(steps):
        nj = (j + 1) % steps
        off = v_wall + j * 2
        noff = v_wall + nj * 2
        faces.append((off + 0, noff + 0, noff + 1, off + 1))
        if j % 4 == 0:
            face_mats.append(1)
        elif j % 4 == 2:
            face_mats.append(2)
        else:
            face_mats.append(0)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_wayfinding_signage(name, mat_concrete, mat_metal, mat_light):
    verts = []
    faces = []
    face_mats = []
    positions = [
        (-10.0, 130.0, 0.1), (10.0, 130.0, 0.1),
        (-10.0, -130.0, 0.1), (10.0, -130.0, 0.1)
    ]
    for px, py, pz in positions:
        def add_box(lx, ly, lz, sx, sy, sz, mat):
            v_offset = len(verts)
            loc_verts = [
                (-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)
            ]
            for lv in loc_verts:
                verts.append((px + sx + lv[0], py + sy + lv[1], pz + sz + lv[2]))
            faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
            faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
            faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
            faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
            faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
            faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
            for _ in range(6):
                face_mats.append(mat)
        # Concrete base
        add_box(0.8, 0.5, 0.6, 0.0, 0.0, 0.3, 0)
        # Metal frame support
        add_box(0.7, 0.2, 2.2, 0.0, 0.0, 1.7, 1)
        # Light screen
        add_box(0.5, 0.22, 0.3, 0.0, 0.0, 2.3, 2)
        
        # Stylized map graphics on the front and back of the light screen
        for side in [-1, 1]:
            # Outer stadium oval ring representation
            add_box(0.32, 0.01, 0.16, 0.0, 0.115 * side, 2.3, 1)
            # Cross paths
            add_box(0.02, 0.01, 0.12, -0.1, 0.115 * side, 2.3, 1)
            add_box(0.02, 0.01, 0.12, 0.1, 0.115 * side, 2.3, 1)
        
    # 3 High-Fidelity Directional Signposts (Phase 5)
    signpost_locations = [
        (0.0, -135.0),       # South Entrance Plaza
        (-110.0, -25.0),     # Gym/Warmup Split
        (110.0, -25.0)       # Shop/Flagship Split
    ]
    
    for sx, sy in signpost_locations:
        sz = get_terrain_height(sx, sy)
        
        def add_box_signpost(lx, ly, lz, tx, ty, tz, mat, rz=0.0):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = dx * cos_z - dy * sin_z
                ry = dx * sin_z + dy * cos_z
                verts.append((sx + tx + rx, sy + ty + ry, sz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        # Concrete base collar (index 0 - concrete)
        add_box_signpost(0.35, 0.35, 0.4, 0.0, 0.0, 0.2, 0)
        
        # Vertical support post (index 1 - metal)
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, sy, sz + 0.4), (sx, sy, sz + 2.4), 0.05, steps=5)
        
        # Plaque 1 (pointing North-East / 45 deg, at height 2.25)
        r_plaque1 = math.radians(45)
        add_box_signpost(0.48, 0.04, 0.16, 0.16 * math.cos(r_plaque1), 0.16 * math.sin(r_plaque1), 2.25, 1, rz=r_plaque1)
        # Small emissive accent line (index 2 - light)
        add_box_signpost(0.38, 0.05, 0.02, 0.16 * math.cos(r_plaque1), 0.16 * math.sin(r_plaque1), 2.25, 2, rz=r_plaque1)
        
        # Plaque 2 (pointing North-West / 135 deg, at height 2.0)
        r_plaque2 = math.radians(135)
        add_box_signpost(0.48, 0.04, 0.16, 0.16 * math.cos(r_plaque2), 0.16 * math.sin(r_plaque2), 2.0, 1, rz=r_plaque2)
        # Small emissive accent line (index 2 - light)
        add_box_signpost(0.38, 0.05, 0.02, 0.16 * math.cos(r_plaque2), 0.16 * math.sin(r_plaque2), 2.0, 2, rz=r_plaque2)
        
        # Plaque 3 (pointing South-East / -45 deg, at height 1.75)
        r_plaque3 = math.radians(-45)
        add_box_signpost(0.48, 0.04, 0.16, 0.16 * math.cos(r_plaque3), 0.16 * math.sin(r_plaque3), 1.75, 1, rz=r_plaque3)
        # Small emissive accent line (index 2 - light)
        add_box_signpost(0.38, 0.05, 0.02, 0.16 * math.cos(r_plaque3), 0.16 * math.sin(r_plaque3), 1.75, 2, rz=r_plaque3)
        
    # Phase 7: Plaza Digital Advertising Pylons
    pylon_locations = [
        (105.0, 15.0, math.pi/4),     # East Plaza
        (-105.0, 15.0, -math.pi/4)    # West Plaza
    ]
    
    for px, py, rz in pylon_locations:
        pz = get_terrain_height(px, py)
        
        def add_box_pylon(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((px + rx, py + ry, pz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box_pylon(0.8, 0.4, 0.3, 0.0, 0.0, 0.15, 0)
        add_box_pylon(0.65, 0.22, 3.0, 0.0, 0.0, 1.8, 1)
        add_box_pylon(0.55, 0.24, 2.4, 0.0, 0.0, 2.0, 2)
        add_box_pylon(0.02, 0.23, 0.1, -0.315, 0.0, 3.1, 2)
        add_box_pylon(0.02, 0.23, 0.1, 0.315, 0.0, 3.1, 2)

    # Phase 8: Stadium Entrance Admission Turnstiles at Gates A, B, C, D
    gates = [
        (0.0, 81.2, 0.0),         # Gate A
        (0.0, -81.2, math.pi),     # Gate B
        (81.2, 0.0, -math.pi/2),   # Gate C
        (-81.2, 0.0, math.pi/2)    # Gate D
    ]
    
    for gx, gy, rz in gates:
        gz = get_terrain_height(gx, gy)
        
        def add_box_turnstile(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((gx + rx, gy + ry, gz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        for offset in [-2.25, -0.75, 0.75, 2.25]:
            add_box_turnstile(0.3, 0.8, 1.0, offset, 0.0, 0.5, 1)
            add_box_turnstile(0.16, 0.16, 0.04, offset, -0.2, 1.02, 2)
            add_box_turnstile(0.12, 0.12, 0.12, offset - 0.2, 0.0, 0.8, 1)
            add_box_turnstile(0.04, 0.6, 0.04, offset - 0.35, 0.25, 0.8, 1)
            add_box_turnstile(0.04, 0.6, 0.04, offset - 0.35, -0.25, 0.8, 1)

        # Phase 9: Walk-through Security Metal Detectors
        for offset in [-1.5, 0.0, 1.5]:
            # Left side panel (index 1 - metal)
            add_box_turnstile(0.15, 0.8, 2.2, offset - 0.45, 1.2, 1.1, 1)
            # Right side panel (index 1)
            add_box_turnstile(0.15, 0.8, 2.2, offset + 0.45, 1.2, 1.1, 1)
            # Top header arch (index 1)
            add_box_turnstile(1.05, 0.8, 0.15, offset, 1.2, 2.275, 1)
            # LED status display panel (index 2 - light)
            add_box_turnstile(0.6, 0.04, 0.06, offset, 0.78, 2.275, 2)

            # Phase 12: Turnstile Dome Surveillance Security Cameras
            # Metal mounting bracket (index 1)
            add_box_turnstile(0.12, 0.12, 0.06, offset, 1.2, 2.38, 1)
            # Spherical dome casing (index 0 - concrete/plastic)
            add_box_turnstile(0.1, 0.1, 0.10, offset, 1.2, 2.45, 0)
            # Glowing lens status light (index 4 - red/orange)
            add_box_turnstile(0.04, 0.04, 0.04, offset, 1.12, 2.43, 4)

        # Phase 11: Self-Service Ticketing Kiosk (placed at the side of turnstiles)
        # concrete base pedestal (index 0)
        add_box_turnstile(0.5, 0.5, 0.15, -4.2, -1.2, 0.075, 0)
        # metal cabinet housing (index 1)
        add_box_turnstile(0.4, 0.4, 1.2, -4.2, -1.2, 0.75, 1)
        # glowing glass console screen (index 2)
        add_box_turnstile(0.28, 0.02, 0.35, -4.2, -1.36, 1.0, 2)
        add_box_turnstile(0.32, 0.04, 0.04, -4.2, -1.36, 0.75, 2)

    # Phase 11: Blue-Light Emergency Help Points (absolute placement)
    def add_box_abs(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    help_points = [
        (65.0, -68.0),     # South pond deck junction
        (-148.0, -25.0)    # Gym/Shop path split
    ]
    for px, py in help_points:
        pz = get_terrain_height(px, py)
        # Blue main post (index 3 - blue material)
        add_box_abs(px, py, pz + 1.1, 0.22, 0.22, 2.2, 3)
        # Emergency console panel (index 1 - metal)
        add_box_abs(px, py - 0.12, pz + 1.2, 0.16, 0.04, 0.45, 1)
        # Red call button (index 4 - orange/red)
        add_box_abs(px, py - 0.14, pz + 1.15, 0.05, 0.02, 0.05, 4)
        # Top dome cap (index 1 - metal)
        add_box_abs(px, py, pz + 2.24, 0.26, 0.26, 0.08, 1)
        # Glowing blue dome light (index 3 - blue)
        add_box_abs(px, py, pz + 2.34, 0.15, 0.15, 0.12, 3)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_light)
    
    mat_blue = bpy.data.materials.get("Stadium_Blue")
    if mat_blue:
        obj.data.materials.append(mat_blue) # 3
    else:
        obj.data.materials.append(mat_metal)
        
    mat_orange = bpy.data.materials.get("Stadium_Orange")
    if mat_orange:
        obj.data.materials.append(mat_orange) # 4
    else:
        obj.data.materials.append(mat_metal)

    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_interactive_map_board(name, material_metal, material_concrete, material_light, material_neon):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    mx, my = 7.0, -128.0
    mz = get_terrain_height(mx, my)
    
    add_box(mx - 0.7, my, mz + 1.0, 0.08, 0.08, 2.0, 0)
    add_box(mx + 0.7, my, mz + 1.0, 0.08, 0.08, 2.0, 0)
    add_box(mx, my, mz + 1.4, 1.6, 0.16, 1.2, 0)
    add_box(mx - 0.7, my, mz + 0.15, 0.22, 0.22, 0.3, 1)
    add_box(mx + 0.7, my, mz + 0.15, 0.22, 0.22, 0.3, 1)
    
    add_box(mx, my - 0.05, mz + 1.4, 1.5, 0.08, 1.1, 2)
    
    add_box(mx - 0.2, my - 0.10, mz + 1.4, 0.4, 0.02, 0.3, 3)
    add_box(mx - 0.2, my - 0.10, mz + 1.2, 0.04, 0.02, 0.2, 0)
    add_box(mx + 0.2, my - 0.10, mz + 1.4, 0.3, 0.02, 0.04, 0)
    add_box(mx + 0.5, my - 0.10, mz + 1.7, 0.03, 0.02, 0.16, 3)
    add_box(mx + 0.5, my - 0.10, mz + 1.7, 0.16, 0.02, 0.03, 3)
    
    # Phase 6: 4 new interactive map kiosks at the main plazas
    kiosks = [
        (0.0, 140.0, 0.0),          # North Plaza
        (0.0, -140.0, math.pi),     # South Plaza
        (140.0, 0.0, -math.pi/2),   # East Plaza
        (-140.0, 0.0, math.pi/2)    # West Plaza
    ]
    
    for kx, ky, rz in kiosks:
        kz = get_terrain_height(kx, ky)
        
        def add_box_kiosk(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((kx + rx, ky + ry, kz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box_kiosk(0.8, 0.8, 0.12, 0.0, 0.0, 0.06, 1)
        add_box_kiosk(0.5, 0.22, 1.3, 0.0, 0.0, 0.77, 0)
        add_box_kiosk(0.42, 0.12, 0.8, 0.0, 0.0, 1.6, 2)
        add_box_kiosk(0.44, 0.14, 0.04, 0.0, 0.0, 1.2, 3)
        add_box_kiosk(0.44, 0.14, 0.04, 0.0, 0.0, 2.0, 3)
        add_box_kiosk(0.32, 0.01, 0.2, 0.0, -0.16, 1.5, 3)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def add_sphere_ellipsoid(verts, faces, face_mats, mat_idx, center, radii, rings=8, segments=12):
    v_start = len(verts)
    cx, cy, cz = center
    rx, ry, rz = radii
    for i in range(rings + 1):
        theta = i * math.pi / rings
        sin_theta = math.sin(theta)
        cos_theta = math.cos(theta)
        for j in range(segments):
            phi = j * 2 * math.pi / segments
            x = cx + rx * sin_theta * math.cos(phi)
            y = cy + ry * sin_theta * math.sin(phi)
            z = cz + rz * cos_theta
            verts.append((x, y, z))
            
    for i in range(rings):
        for j in range(segments):
            next_j = (j + 1) % segments
            v0 = v_start + i * segments + j
            v1 = v_start + i * segments + next_j
            v2 = v_start + (i + 1) * segments + next_j
            v3 = v_start + (i + 1) * segments + j
            faces.append((v0, v1, v2, v3))
            face_mats.append(mat_idx)

def add_cylinder_between_points(verts, faces, face_mats, mat_idx, p1, p2, r, steps=8):
    v_start = len(verts)
    p1x, p1y, p1z = p1
    p2x, p2y, p2z = p2
    dx = p2x - p1x
    dy = p2y - p1y
    dz = p2z - p1z
    length = math.sqrt(dx*dx + dy*dy + dz*dz)
    if length < 0.001:
        return
    ux, uy, uz = dx/length, dy/length, dz/length
    
    if abs(ux) < 0.9:
        hx, hy, hz = 1.0, 0.0, 0.0
    else:
        hx, hy, hz = 0.0, 1.0, 0.0
        
    v1_x = uy*hz - uz*hy
    v1_y = uz*hx - ux*hz
    v1_z = ux*hy - uy*hx
    v1_len = math.sqrt(v1_x*v1_x + v1_y*v1_y + v1_z*v1_z)
    v1_x, v1_y, v1_z = v1_x/v1_len, v1_y/v1_len, v1_z/v1_len
    
    v2_x = uy*v1_z - uz*v1_y
    v2_y = uz*v1_x - ux*v1_z
    v2_z = ux*v1_y - uy*v1_x
    
    for i in range(steps):
        angle = i * 2 * math.pi / steps
        cx = r * math.cos(angle)
        cy = r * math.sin(angle)
        ox = cx * v1_x + cy * v2_x
        oy = cx * v1_y + cy * v2_y
        oz = cx * v1_z + cy * v2_z
        verts.append((p1x + ox, p1y + oy, p1z + oz))
        verts.append((p2x + ox, p2y + oy, p2z + oz))
        
    for i in range(steps):
        next_i = (i + 1) % steps
        v0 = v_start + 2 * i
        v1 = v_start + 2 * i + 1
        v2 = v_start + 2 * next_i + 1
        v3 = v_start + 2 * next_i
        faces.append((v0, v1, v2, v3))
        face_mats.append(mat_idx)
        
    v_cap1 = [v_start + 2 * (steps - 1 - i) for i in range(steps)]
    v_cap2 = [v_start + 2 * i + 1 for i in range(steps)]
    faces.append(tuple(v_cap1))
    face_mats.append(mat_idx)
    faces.append(tuple(v_cap2))
    face_mats.append(mat_idx)

def create_procedural_dog(name="CustomDog"):
    clear_scene()
    
    mat_fur = create_material("Dog_Fur", (0.5, 0.4, 0.35, 1.0), roughness=0.6)
    mat_secondary = create_material("Dog_Secondary", (0.9, 0.9, 0.88, 1.0), roughness=0.6)
    mat_eyes = create_material("Dog_Eyes", (0.05, 0.05, 0.05, 1.0), roughness=0.1, metallic=0.9)
    mat_collar = create_material("Dog_Collar", (1.0, 0.2, 0.2, 1.0), roughness=0.5, emissive=2.0)
    
    verts = []
    faces = []
    face_mats = []
    
    # 1. Body
    body_center = (0.0, 0.0, 0.6)
    add_sphere_ellipsoid(verts, faces, face_mats, 0, body_center, (0.2, 0.4, 0.2))
    
    # 2. Neck & Head
    head_center = (0.0, 0.42, 0.9)
    add_sphere_ellipsoid(verts, faces, face_mats, 0, head_center, (0.16, 0.16, 0.16))
    
    # Snout
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (0.0, 0.54, 0.86), (0.08, 0.12, 0.08))
    
    # Nose & Eyes
    add_sphere_ellipsoid(verts, faces, face_mats, 2, (0.0, 0.65, 0.89), (0.03, 0.03, 0.03))
    add_sphere_ellipsoid(verts, faces, face_mats, 2, (-0.07, 0.50, 0.96), (0.02, 0.02, 0.02))
    add_sphere_ellipsoid(verts, faces, face_mats, 2, (0.07, 0.50, 0.96), (0.02, 0.02, 0.02))
    
    # Ears
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.1, 0.38, 1.02), (-0.16, 0.35, 1.15), 0.04)
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.1, 0.38, 1.02), (0.16, 0.35, 1.15), 0.04)
    
    # Neck & Collar
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.0, 0.2, 0.7), (0.0, 0.38, 0.86), 0.11)
    add_cylinder_between_points(verts, faces, face_mats, 3, (0.0, 0.28, 0.77), (0.0, 0.29, 0.79), 0.125)
    
    # 3. Tail
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.0, -0.38, 0.65), (0.0, -0.48, 0.78), 0.05)
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.0, -0.48, 0.78), (0.0, -0.52, 0.92), 0.045)
    add_cylinder_between_points(verts, faces, face_mats, 1, (0.0, -0.52, 0.92), (0.0, -0.54, 1.00), 0.035)
    
    # 4. Legs
    # Front Left
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.14, 0.22, 0.55), (-0.14, 0.22, 0.32), 0.06)
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.14, 0.22, 0.32), (-0.14, 0.24, 0.06), 0.05)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (-0.14, 0.26, 0.03), (0.05, 0.06, 0.03))
    
    # Front Right
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.14, 0.22, 0.55), (0.14, 0.22, 0.32), 0.06)
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.14, 0.22, 0.32), (0.14, 0.24, 0.06), 0.05)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (0.14, 0.26, 0.03), (0.05, 0.06, 0.03))
    
    # Back Left
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.14, -0.22, 0.55), (-0.14, -0.22, 0.32), 0.07)
    add_cylinder_between_points(verts, faces, face_mats, 0, (-0.14, -0.22, 0.32), (-0.14, -0.20, 0.06), 0.05)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (-0.14, -0.18, 0.03), (0.05, 0.06, 0.03))
    
    # Back Right
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.14, -0.22, 0.55), (0.14, -0.22, 0.32), 0.07)
    add_cylinder_between_points(verts, faces, face_mats, 0, (0.14, -0.22, 0.32), (0.14, -0.20, 0.06), 0.05)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (0.14, -0.18, 0.03), (0.05, 0.06, 0.03))
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_fur)
    obj.data.materials.append(mat_secondary)
    obj.data.materials.append(mat_eyes)
    obj.data.materials.append(mat_collar)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_futuristic_columns(name, N, rx, ry, h_start, h_end, width, depth, material, mat_metal, mat_neon):
    verts = []
    faces = []
    face_mats = []
    
    num_segs = 6
    for j in range(N):
        angle = 2 * math.pi * j / N
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        p1_x, p1_y = get_stadium_point(angle - 0.005, rx, ry)
        p2_x, p2_y = get_stadium_point(angle + 0.005, rx, ry)
        tangent_ang = math.atan2(p2_y - p1_y, p2_x - p1_x)
        rot_z = tangent_ang - math.pi / 2
        c_r_cos = math.cos(rot_z)
        c_r_sin = math.sin(rot_z)
        
        col_verts_indices = []
        for s in range(num_segs + 1):
            t = s / num_segs
            z_val = h_start + t * (h_end - h_start)
            
            curve_offset = t * t * 1.8
            c_x, c_y = get_stadium_point(angle, rx + curve_offset, ry + curve_offset)
            
            seg_w = width * (1.2 - 0.4 * math.sin(t * math.pi))
            seg_d = depth * (1.2 - 0.4 * math.sin(t * math.pi))
            
            v_offset = len(verts)
            b_local = [
                (-seg_w/2, -seg_d/2),
                ( seg_w/2, -seg_d/2),
                ( seg_w/2,  seg_d/2),
                (-seg_w/2,  seg_d/2)
            ]
            for lx, ly in b_local:
                rx_val = lx * c_r_cos - ly * c_r_sin
                ry_val = lx * c_r_sin + ly * c_r_cos
                verts.append((c_x + rx_val, c_y + ry_val, z_val))
                
            col_verts_indices.append(v_offset)
            
        for s in range(num_segs):
            v_curr = col_verts_indices[s]
            v_next = col_verts_indices[s+1]
            mat_idx = 1 if (s == 3) else 0
            
            faces.append((v_curr + 0, v_curr + 1, v_next + 1, v_next + 0))
            faces.append((v_curr + 1, v_curr + 2, v_next + 2, v_next + 1))
            faces.append((v_curr + 2, v_curr + 3, v_next + 3, v_next + 2))
            faces.append((v_curr + 3, v_curr + 0, v_next + 0, v_next + 3))
            
            for _ in range(4):
                face_mats.append(mat_idx)
                
        v_bot = col_verts_indices[0]
        v_top = col_verts_indices[-1]
        faces.append((v_bot + 0, v_bot + 3, v_bot + 2, v_bot + 1))
        faces.append((v_top + 0, v_top + 1, v_top + 2, v_top + 3))
        face_mats.append(0)
        face_mats.append(0)
        
        # Add diagonal cross-bracing structural steel struts (dia-grid) between adjacent pillars
        next_angle = 2 * math.pi * ((j + 1) % N) / N
        cos_an = math.cos(next_angle)
        sin_an = math.sin(next_angle)
        
        # Strut 1: base to mid
        p_bot = (rx * cos_a, ry * sin_a, h_start)
        p_mid_next = ((rx + 0.45) * cos_an, (ry + 0.45) * sin_an, h_start + 0.5 * (h_end - h_start))
        add_cylinder_between_points(verts, faces, face_mats, 2, p_bot, p_mid_next, 0.08, steps=4)
        
        # Strut 2: mid to top
        p_mid = ((rx + 0.45) * cos_a, (ry + 0.45) * sin_a, h_start + 0.5 * (h_end - h_start))
        p_top_next = ((rx + 1.8) * cos_an, (ry + 1.8) * sin_an, h_end)
        add_cylinder_between_points(verts, faces, face_mats, 2, p_mid, p_top_next, 0.08, steps=4)

        # Strut 3: mid to base next
        p_bot_next = (rx * cos_an, ry * sin_an, h_start)
        add_cylinder_between_points(verts, faces, face_mats, 2, p_mid, p_bot_next, 0.08, steps=4)

        # Strut 4: top to mid next
        p_top = ((rx + 1.8) * cos_a, (ry + 1.8) * sin_a, h_end)
        add_cylinder_between_points(verts, faces, face_mats, 2, p_top, p_mid_next, 0.08, steps=4)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material)  # idx 0
    obj.data.materials.append(mat_neon)  # idx 1
    obj.data.materials.append(mat_metal) # idx 2
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_futuristic_panels(name, rx, ry, z, height, mat_glass, mat_metal, mat_neon):
    verts = []
    faces = []
    face_mats = []
    
    N = 72
    dh = height / 2.0
    for j in range(N):
        ang1 = 2 * math.pi * j / N
        ang2 = 2 * math.pi * (j + 1) / N
        
        px1, py1 = get_stadium_point(ang1, rx, ry)
        px2, py2 = get_stadium_point(ang2, rx, ry)
        px3, py3 = get_stadium_point(ang1, rx + 0.5, ry + 0.5)
        px4, py4 = get_stadium_point(ang2, rx + 0.5, ry + 0.5)
        px5, py5 = get_stadium_point(ang1, rx + 1.0, ry + 1.0)
        px6, py6 = get_stadium_point(ang2, rx + 1.0, ry + 1.0)
        
        p1 = (px1, py1, z)
        p2 = (px2, py2, z)
        p3 = (px3, py3, z + dh)
        p4 = (px4, py4, z + dh)
        p5 = (px5, py5, z + height)
        p6 = (px6, py6, z + height)
        
        for pts in [(p1, p2, p4, p3), (p3, p4, p6, p5)]:
            v_off = len(verts)
            verts.extend(pts)
            faces.append((v_off + 0, v_off + 1, v_off + 2, v_off + 3))
            face_mats.append(0)
            
            add_cylinder_between_points(verts, faces, face_mats, 1, pts[0], pts[1], 0.02)
            add_cylinder_between_points(verts, faces, face_mats, 2, pts[1], pts[2], 0.015)
            add_cylinder_between_points(verts, faces, face_mats, 2, pts[2], pts[3], 0.015)
            add_cylinder_between_points(verts, faces, face_mats, 1, pts[3], pts[0], 0.02)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_glass)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_magnetic_stabilizers(name, mat_metal, mat_neon):
    verts = []
    faces = []
    face_mats = []
    
    N = 72
    rod_r = 0.035
    
    for j in range(N):
        angle = 2 * math.pi * j / N
        
        x_col, y_col = get_stadium_point(angle, 82.5, 82.5 + 43.0)
        z_col = 18.0
        
        x_truss, y_truss = get_stadium_point(angle, 58.0, 58.0 + 43.0)
        z_truss_val = 16.5
        
        p1 = (x_col, y_col, z_col)
        p2 = (x_truss, y_truss, z_truss_val)
        
        dx = p2[0] - p1[0]
        dy = p2[1] - p1[1]
        dz = p2[2] - p1[2]
        length = math.sqrt(dx*dx + dy*dy + dz*dz)
        if length < 0.01:
            continue
            
        ux, uy, uz = dx/length, dy/length, dz/length
        if abs(ux) < 0.9:
            hx, hy, hz = 1.0, 0.0, 0.0
        else:
            hx, hy, hz = 0.0, 1.0, 0.0
            
        v1_x = uy*hz - uz*hy
        v1_y = uz*hx - ux*hz
        v1_z = ux*hy - uy*hx
        v1_len = math.sqrt(v1_x*v1_x + v1_y*v1_y + v1_z*v1_z)
        v1_x, v1_y, v1_z = v1_x/v1_len, v1_y/v1_len, v1_z/v1_len
        
        offset = 0.15
        p1_left = (p1[0] - v1_x * offset, p1[1] - v1_y * offset, p1[2] - v1_z * offset)
        p2_left = (p2[0] - v1_x * offset, p2[1] - v1_y * offset, p2[2] - v1_z * offset)
        p1_right = (p1[0] + v1_x * offset, p1[1] + v1_y * offset, p1[2] + v1_z * offset)
        p2_right = (p2[0] + v1_x * offset, p2[1] + v1_y * offset, p2[2] + v1_z * offset)
        
        add_cylinder_between_points(verts, faces, face_mats, 0, p1_left, p2_left, rod_r)
        add_cylinder_between_points(verts, faces, face_mats, 0, p1_right, p2_right, rod_r)
        
        for t in [0.25, 0.5, 0.75]:
            mx = p1[0] + t * dx
            my = p1[1] + t * dy
            mz = p1[2] + t * dz
            
            add_cylinder_between_points(verts, faces, face_mats, 1, 
                                        (mx - v1_x * 0.18, my - v1_y * 0.18, mz - v1_z * 0.18), 
                                        (mx + v1_x * 0.18, my + v1_y * 0.18, mz + v1_z * 0.18), 
                                        rod_r * 1.5)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

# Evaluated river points from the Bézier control points
_bezier_pts = [(-120.0, 300.0, 3.0), (-125.0, 150.0, 1.25), (-125.0, 0.0, -0.5), (-125.0, -150.0, -2.25), (-120.0, -300.0, -4.0)]
RIVER_POINTS = []
RIVER_Z = []
for s in range(60):
    t = s / 59.0
    b0 = (1 - t)**4
    b1 = 4 * (1 - t)**3 * t
    b2 = 6 * (1 - t)**2 * t**2
    b3 = 4 * (1 - t) * t**3
    b4 = t**4
    rx = b0 * _bezier_pts[0][0] + b1 * _bezier_pts[1][0] + b2 * _bezier_pts[2][0] + b3 * _bezier_pts[3][0] + b4 * _bezier_pts[4][0]
    ry = b0 * _bezier_pts[0][1] + b1 * _bezier_pts[1][1] + b2 * _bezier_pts[2][1] + b3 * _bezier_pts[3][1] + b4 * _bezier_pts[4][1]
    rz = b0 * _bezier_pts[0][2] + b1 * _bezier_pts[1][2] + b2 * _bezier_pts[2][2] + b3 * _bezier_pts[3][2] + b4 * _bezier_pts[4][2]
    RIVER_POINTS.append((rx, ry))
    RIVER_Z.append(rz)

def get_river_coords_and_dist(x, y):
    min_dist_sq = 1e9
    closest_z = 0.0
    for i in range(len(RIVER_POINTS) - 1):
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        z1 = RIVER_Z[i]
        z2 = RIVER_Z[i+1]
        
        dx = x2 - x1
        dy = y2 - y1
        if dx == 0.0 and dy == 0.0:
            dist_sq = (x - x1)**2 + (y - y1)**2
            tz = z1
        else:
            t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)
            t = max(0.0, min(1.0, t))
            px = x1 + t * dx
            py = y1 + t * dy
            dist_sq = (x - px)**2 + (y - py)**2
            tz = z1 + t * (z2 - z1)
        if dist_sq < min_dist_sq:
            min_dist_sq = dist_sq
            closest_z = tz
    return math.sqrt(min_dist_sq), closest_z

def get_distance_to_river(x, y):
    d, _ = get_river_coords_and_dist(x, y)
    return d

def get_terrain_height(x, y):
    # Calculate distance to main stadium center
    d_center = math.hypot(x, y)
    if d_center < 105.0:
        return 0.0
        
    # Gaussian hill peaks - shifted closer to stadium center (~185-200m radius)
    h1 = 38.0 * math.exp(-((x - 135.0)**2 + (y - 135.0)**2) / (70.0**2))
    h2 = 32.0 * math.exp(-((x + 140.0)**2 + (y + 140.0)**2) / (80.0**2))
    h3 = 28.0 * math.exp(-((x + 130.0)**2 + (y - 130.0)**2) / (65.0**2))
    h4 = 25.0 * math.exp(-((x - 135.0)**2 + (y + 135.0)**2) / (60.0**2))
    
    # Larger undulating wave noise
    noise = 2.5 * math.sin(x * 0.04) * math.cos(y * 0.04)
    
    z_val = h1 + h2 + h3 + h4 + noise
    
    # Compress hills over 5m (Volba A) to max ~16m
    if z_val > 5.0:
        z_val = 5.0 + (z_val - 5.0) * 0.35
        
    # Smooth fade out near the main stadium boundary (between 105m and 125m)
    if d_center < 125.0:
        t = (d_center - 105.0) / 20.0
        z_val *= t
        
    # Smooth fade out near the outer boundary edge (between 270m and 300m)
    if d_center > 270.0:
        t = (300.0 - d_center) / 30.0
        z_val *= max(0.0, t)
        
    # Flatten near the landmarks:
    # 1. Warm-up Campus region: x in [-245, -130], y in [-75, 75]
    dx = max(0.0, -130.0 - x, x - (-245.0))
    dy = max(0.0, -75.0 - y, y - 75.0)
    d_warmup = math.hypot(dx, dy)
    if d_warmup < 20.0:
        t = d_warmup / 20.0
        z_val *= (t * t * (3 - 2 * t))
    elif dx == 0.0 and dy == 0.0:
        z_val = 0.0
        
    # 2. Laboratory (0, 200) - radius 50m
    d_lab = math.hypot(x - 0.0, y - 200.0)
    if d_lab < 50.0:
        t = d_lab / 50.0
        z_val *= (t * t * (3 - 2 * t))
        
    # 3. Shop (180, 0) - radius 50m
    d_shop = math.hypot(x - 180.0, y - 0.0)
    if d_shop < 50.0:
        t = d_shop / 50.0
        z_val *= (t * t * (3 - 2 * t))

    # 4. Flatten pond area (South-East quadrant, radius 108m to 125m)
    ang_pt = math.atan2(y, x)
    if ang_pt < 0:
        ang_pt += 2 * math.pi
    if 1.4 * math.pi < ang_pt < 2.1 * math.pi:
        if d_center < 128.0:
            return 0.0

    # Carve riverbed channel (bottom width 18m, slopes along the river curve)
    d_river, z_river = get_river_coords_and_dist(x, y)
    if d_river < 15.0:
        t = d_river / 15.0
        # River bed is 2m below river Z water level
        z_val = t * max(0.0, z_val) + (1.0 - t) * (z_river - 2.0)
        return z_val
    else:
        return max(0.0, z_val)

def create_park_landscape(name, rx_in, ry_in, rx_out, ry_out, z, thickness, material_grass):
    verts = []
    faces = []
    
    steps = 128
    rings = 12
    
    # Generate grid vertices
    for r in range(rings + 1):
        t = r / rings
        rad_x = rx_in + t * (rx_out - rx_in)
        rad_y = ry_in + t * (ry_out - ry_in)
        
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            
            # Organic boundary waves on outer rings
            current_rx = rad_x
            current_ry = rad_y
            if r >= rings - 2:
                wave = 18.0 * math.sin(angle * 5) + 12.0 * math.cos(angle * 3)
                blend = (r - (rings - 2)) / 2.0
                current_rx += wave * blend
                current_ry += wave * blend
                
            x, y = get_stadium_point(angle, current_rx, current_ry)
            z_val = get_terrain_height(x, y)
            
            # Surface vertex
            verts.append((x, y, z_val))
            # Under-surface vertex
            verts.append((x, y, z_val - thickness))
            
    # Generate faces
    for r in range(rings):
        for j in range(steps):
            next_j = (j + 1) % steps
            
            # Vertices of the quad for the current ring segment
            v00 = (r * steps + j) * 2
            v10 = (r * steps + next_j) * 2
            v01 = ((r + 1) * steps + j) * 2
            v11 = ((r + 1) * steps + next_j) * 2
            
            x00, y00 = verts[v00][0], verts[v00][1]
            x01, y01 = verts[v01][0], verts[v01][1]
            x11, y11 = verts[v11][0], verts[v11][1]
            x10, y10 = verts[v10][0], verts[v10][1]
            
            avg_x = (x00 + x01 + x11 + x10) / 4.0
            avg_y = (y00 + y01 + y11 + y10) / 4.0
            
            # Exclude Warm-up Campus region: x in [-260, -115], y in [-90, 90]
            if -260.0 < avg_x < -115.0 and -90.0 < avg_y < 90.0:
                continue
                
            # Exclude Laboratory base: radius 42m around (0, 200)
            if math.hypot(avg_x - 0.0, avg_y - 200.0) < 42.0:
                continue
                
            # Exclude Shop base: 54m x 54m region centered at (180, 0)
            if -27.0 < avg_x - 180.0 < 27.0 and -27.0 < avg_y < 27.0:
                continue
                
            # Top surface face
            faces.append((v00, v01, v11, v10))
            # Bottom surface face (reversed normal)
            faces.append((v00 + 1, v10 + 1, v11 + 1, v01 + 1))
            
    # Side skirts (inner boundary)
    for j in range(steps):
        next_j = (j + 1) % steps
        v0 = j * 2
        v1 = next_j * 2
        faces.append((v0 + 1, v0, v1, v1 + 1))
        
    # Side skirts (outer boundary)
    for j in range(steps):
        next_j = (j + 1) % steps
        v0 = (rings * steps + j) * 2
        v1 = (rings * steps + next_j) * 2
        faces.append((v0, v0 + 1, v1 + 1, v1))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    # Enable smooth shading
    for poly in mesh.polygons:
        poly.use_smooth = True
        
    if material_grass:
        obj.data.materials.append(material_grass)
        
    return obj

def create_themed_park_paths(name, mat_paving):
    verts = []
    faces = []
    
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    def transform_vertex(vx, vy, vz_offset=0.08):
        rx = vx * cos_t - vy * sin_t + dx
        ry = vx * sin_t + vy * cos_t + dy
        rz = get_terrain_height(rx, ry) + vz_offset
        return (rx, ry, rz)
        
    # 1. Main wide cardinal avenues
    w = 6.0
    # The West cardinal avenue (-85.0, 0.0, -300.0, 0.0, False) is blocked at the Warmup Campus overpass ramp (-150.0)
    for direction in [(0.0, 128.0, 0.0, 300.0, True), (0.0, -128.0, 0.0, -300.0, True),
                      (85.0, 0.0, 300.0, 0.0, False), (-85.0, 0.0, -150.0, 0.0, False)]:
        x1, y1, x2, y2, is_vertical = direction
        v_offset = len(verts)
        steps = 40
        for s in range(steps):
            t = s / (steps - 1)
            cx = x1 + t * (x2 - x1)
            cy = y1 + t * (y2 - y1)
            if is_vertical:
                verts.append(transform_vertex(cx - w/2, cy))
                verts.append(transform_vertex(cx + w/2, cy))
            else:
                verts.append(transform_vertex(cx, cy - w/2))
                verts.append(transform_vertex(cx, cy + w/2))
                
        for s in range(steps - 1):
            v0 = v_offset + 2 * s
            v1 = v_offset + 2 * s + 1
            v2 = v_offset + 2 * (s + 1) + 1
            v3 = v_offset + 2 * (s + 1)
            faces.append((v0, v1, v2, v3))
            
    # 2. Organic winding loops - filtered to exclude segments crossing Warmup Campus
    steps = 256
    for (r_min, r_max) in [(86.0, 91.0), (120.0, 125.0), (180.0, 185.0), (240.0, 245.0)]:
        last_indices = None
        for j in range(steps + 1):
            angle = 2 * math.pi * (j % steps) / steps
            perturb = 3.5 * math.sin(angle * 8.0)
            
            r_in = r_min + perturb
            r_out = r_max + perturb
            
            x_in, y_in = get_stadium_point(angle, r_in, r_in + 43.0)
            x_out, y_out = get_stadium_point(angle, r_out, r_out + 43.0)
            
            # Exclude Warmup Campus box [-255.0, -120.0] x [-85.0, 85.0]
            in_warmup = (-255.0 <= x_in <= -120.0 and -85.0 <= y_in <= 85.0) or \
                        (-255.0 <= x_out <= -120.0 and -85.0 <= y_out <= 85.0)
            if in_warmup:
                last_indices = None
                continue
                
            v_in_idx = len(verts)
            verts.append(transform_vertex(x_in, y_in))
            v_out_idx = len(verts)
            verts.append(transform_vertex(x_out, y_out))
            
            curr_indices = (v_in_idx, v_out_idx)
            if last_indices is not None:
                v0, v1 = last_indices
                v2, v3 = curr_indices
                faces.append((v0, v1, v3, v2))
            last_indices = curr_indices
            
    # 3. Curved diagonal connecting paths (with Southeast bridge clipping)
    for angle_offset in [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]:
        ranges = [(112.0, 280.0)]
        if abs(angle_offset - 7*math.pi/4) < 0.05:
            ranges = [(112.0, 122.0), (135.0, 280.0)]
            
        for r_start, r_end in ranges:
            last_indices = None
            num_steps = 30 if (r_end - r_start < 25.0) else 60
            for s in range(num_steps):
                t = s / (num_steps - 1)
                r = r_start + t * (r_end - r_start)
                t_global = (r - 110.0) / 170.0
                t_global = max(0.0, min(1.0, t_global))
                ang = angle_offset + 0.15 * math.sin(t_global * math.pi * 2)
                
                pw = 4.0
                cos_ang = math.cos(ang)
                sin_ang = math.sin(ang)
                px = -sin_ang * (pw/2)
                py = cos_ang * (pw/2)
                
                cx, cy = get_stadium_point(ang, r, r + 43.0)
                
                # Exclude Warmup Campus box [-255.0, -120.0] x [-85.0, 85.0]
                in_warmup = (-255.0 <= cx <= -120.0 and -85.0 <= cy <= 85.0)
                if in_warmup:
                    last_indices = None
                    continue
                    
                v_in_idx = len(verts)
                verts.append(transform_vertex(cx - px, cy - py))
                v_out_idx = len(verts)
                verts.append(transform_vertex(cx + px, cy + py))
                
                curr_indices = (v_in_idx, v_out_idx)
                if last_indices is not None:
                    v0, v1 = last_indices
                    v2, v3 = curr_indices
                    faces.append((v0, v1, v3, v2))
                last_indices = curr_indices
                
    # 4. Sweeping converging paths to the South Entrance (y = -142)
    for side in [1.0, -1.0]:
        v_offset = len(verts)
        num_steps = 50
        pw = 5.0
        for s in range(num_steps):
            t = s / (num_steps - 1)
            px = side * (1.0 - t) * 105.0
            py = (1.0 - t) * 0.0 + t * -142.0 - 10.0 * math.sin(t * math.pi)
            
            if s < num_steps - 1:
                t_next = (s + 1) / (num_steps - 1)
                px_next = side * (1.0 - t_next) * 105.0
                py_next = (1.0 - t_next) * 0.0 + t_next * -142.0 - 10.0 * math.sin(t_next * math.pi)
                dx = px_next - px
                dy = py_next - py
            else:
                t_prev = (s - 1) / (num_steps - 1)
                px_prev = side * (1.0 - t_prev) * 105.0
                py_prev = (1.0 - t_prev) * 0.0 + t_prev * -142.0 - 10.0 * math.sin(t_prev * math.pi)
                dx = px - px_prev
                dy = py - py_prev
                
            length = math.sqrt(dx*dx + dy*dy)
            ux, uy = -dy/length, dx/length
            
            verts.append(transform_vertex(px - ux * (pw/2), py - uy * (pw/2)))
            verts.append(transform_vertex(px + ux * (pw/2), py + uy * (pw/2)))
            
        for s in range(num_steps - 1):
            v0 = v_offset + 2 * s
            v1 = v_offset + 2 * s + 1
            v2 = v_offset + 2 * (s + 1) + 1
            v3 = v_offset + 2 * (s + 1)
            faces.append((v0, v1, v2, v3))
            
    # 5. Radial connecting paths (Northeast, Northwest, Southwest shortcuts)
    pw = 4.0
    for ang in [math.pi/3, 2*math.pi/3, 4*math.pi/3]:
        last_indices = None
        r_start = 118.0
        r_end = 220.0
        num_steps = 45
        cos_ang = math.cos(ang)
        sin_ang = math.sin(ang)
        px = -sin_ang * (pw/2)
        py = cos_ang * (pw/2)
        for s in range(num_steps):
            t = s / (num_steps - 1)
            r = r_start + t * (r_end - r_start)
            cx, cy = get_stadium_point(ang, r, r + 43.0)
            
            # Exclude Warmup Campus box [-255.0, -120.0] x [-85.0, 85.0]
            in_warmup = (-255.0 <= cx <= -120.0 and -85.0 <= cy <= 85.0)
            if in_warmup:
                last_indices = None
                continue
                
            v_in_idx = len(verts)
            verts.append(transform_vertex(cx - px, cy - py))
            v_out_idx = len(verts)
            verts.append(transform_vertex(cx + px, cy + py))
            
            curr_indices = (v_in_idx, v_out_idx)
            if last_indices is not None:
                v0, v1 = last_indices
                v2, v3 = curr_indices
                faces.append((v0, v1, v3, v2))
            last_indices = curr_indices
            
    # 6. Pathway Intersection Circular Plazas
    def add_intersection_plaza(cx, cy):
        v_base = len(verts)
        verts.append(transform_vertex(cx, cy, vz_offset=0.09))
        p_steps = 24
        for s in range(p_steps):
            ang = 2 * math.pi * s / p_steps
            verts.append(transform_vertex(cx + 10.0 * math.cos(ang), cy + 10.0 * math.sin(ang), vz_offset=0.09))
        for s in range(p_steps):
            ns = (s + 1) % p_steps
            faces.append((v_base, v_base + 1 + s, v_base + 1 + ns))
            
        v_p1 = len(verts)
        for s in range(p_steps):
            ang = 2 * math.pi * s / p_steps
            verts.append(transform_vertex(cx + 3.0 * math.cos(ang), cy + 3.0 * math.sin(ang), vz_offset=0.09))
            verts.append(transform_vertex(cx + 3.0 * math.cos(ang), cy + 3.0 * math.sin(ang), vz_offset=0.55))
        for s in range(p_steps):
            ns = (s + 1) % p_steps
            faces.append((v_p1 + 2*s, v_p1 + 2*s + 1, v_p1 + 2*ns + 1, v_p1 + 2*ns))
            
        v_soil = len(verts)
        verts.append(transform_vertex(cx, cy, vz_offset=0.53))
        for s in range(p_steps):
            ang = 2 * math.pi * s / p_steps
            verts.append(transform_vertex(cx + 2.8 * math.cos(ang), cy + 2.8 * math.sin(ang), vz_offset=0.53))
        for s in range(p_steps):
            ns = (s + 1) % p_steps
            faces.append((v_soil, v_soil + 1 + s, v_soil + 1 + ns))
            
    add_intersection_plaza(0.0, 240.0)
    add_intersection_plaza(0.0, -240.0)
    add_intersection_plaza(240.0, 0.0)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if mat_paving:
        obj.data.materials.append(mat_paving)
        
    return obj

def is_point_on_path(x, y):
    # Inverse transform the world point (x, y) into the local coordinate system
    # of the shifted/rotated Park_Paths to align collision check with physical rendering.
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    
    tx = x - dx
    ty = y - dy
    cos_t, sin_t = math.cos(-theta), math.sin(-theta)
    rx = tx * cos_t - ty * sin_t
    ry = tx * sin_t + ty * cos_t

    if ry >= 43.0:
        r_stad = math.hypot(rx, ry - 43.0)
    elif ry <= -43.0:
        r_stad = math.hypot(rx, ry + 43.0)
    else:
        r_stad = abs(rx)
        
    angle = math.atan2(ry, rx)
    if angle < 0:
        angle += 2 * math.pi
        
    # 1. Main wide cardinal avenues
    if abs(rx) < 4.0 and ((ry >= 128.0 and ry <= 300.0) or (ry <= -128.0 and ry >= -300.0)):
        return True
    if abs(ry) < 4.0 and ((rx >= 82.0 and rx <= 300.0) or (rx <= -82.0 and rx >= -300.0)):
        return True

    # 2. Organic winding loops
    perturb = 3.5 * math.sin(angle * 8.0)
    for r_min, r_max in [(86.0, 91.0), (120.0, 125.0), (180.0, 185.0), (240.0, 245.0)]:
        if r_stad >= r_min + perturb and r_stad <= r_max + perturb:
            return True

    # 3. Curved diagonal connecting paths
    for angle_offset in [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]:
        if r_stad >= 110.0 and r_stad <= 280.0:
            t = (r_stad - 110.0) / 170.0
            t = max(0.0, min(1.0, t))
            ang = angle_offset + 0.15 * math.sin(t * math.pi * 2.0)
            ang_diff = (angle - ang + math.pi) % (2.0 * math.pi) - math.pi
            if r_stad * abs(ang_diff) < 3.5:
                return True
                
    # 4. Converging paths to Main South Entrance
    for side in [1.0, -1.0]:
        min_dist_sq = 99999.0
        for s_idx in range(20):
            t_val = s_idx / 19.0
            px = side * (1.0 - t_val) * 105.0
            py = (1.0 - t_val) * 0.0 + t_val * -142.0 - 10.0 * math.sin(t_val * math.pi)
            dist_sq = (rx - px)**2 + (ry - py)**2
            if dist_sq < min_dist_sq:
                min_dist_sq = dist_sq
        if min_dist_sq < 12.25: # radius 3.5m
            return True

    # 5. Bridge / Pond Southeast diagonal (1.75 * pi)
    if abs((angle - 1.75 * math.pi + math.pi) % (2.0 * math.pi) - math.pi) < 0.25 and r_stad > 98.0 and r_stad < 132.0:
        return True

    # 6. Radial connecting paths (Northeast, Northwest, Southwest shortcuts)
    if r_stad >= 118.0 and r_stad <= 220.0:
        for ang in [math.pi/3, 2*math.pi/3, 4*math.pi/3]:
            ang_diff = (angle - ang + math.pi) % (2.0 * math.pi) - math.pi
            if r_stad * abs(ang_diff) < 2.5: # 4.0m width + 0.5m buffer
                return True

    return False

def create_themed_trees_and_vegetation(name, mat_trunk, mat_core, mat_crystal, mat_greenery, mat_sakura_trunk, mat_sakura_blossom, mat_bamboo, mat_pine_canopy):
    verts = []
    faces = []
    face_mats = []
    
    random.seed(999)
    # Increase tree count to 1200 for the expanded 300m park landscape
    for i in range(1200):
        angle = random.uniform(0, 2 * math.pi)
        radius = random.uniform(90.0, 290.0)
        
        tx, ty = get_stadium_point(angle, radius, radius + 43.0)
        tz = get_terrain_height(tx, ty)
        
        # Pathway proximity exclusion (radial check at 6.5m and 3.25m)
        on_path = False
        if is_point_on_path(tx, ty):
            on_path = True
        else:
            for ang_check in range(8):
                ach = ang_check * 2 * math.pi / 8
                if is_point_on_path(tx + 6.5 * math.cos(ach), ty + 6.5 * math.sin(ach)):
                    on_path = True
                    break
            if not on_path:
                for ang_check in range(4):
                    ach = ang_check * 2 * math.pi / 4
                    if is_point_on_path(tx + 3.25 * math.cos(ach), ty + 3.25 * math.sin(ach)):
                        on_path = True
                        break
        if on_path:
            continue
            
        # Exclude Warm-up Campus region: x in [-255, -120], y in [-85, 85]
        if -255.0 < tx < -120.0 and -85.0 < ty < 85.0:
            continue
            
        # Exclude river channel (river width 18m, exclude within 13m of centerline)
        d_river, _ = get_river_coords_and_dist(tx, ty)
        if d_river < 13.0:
            continue
            
        # Exclude pond area (radius 108m to 132m in SE quadrant)
        d_center = math.hypot(tx, ty)
        ang_pt = math.atan2(ty, tx)
        if ang_pt < 0:
            ang_pt += 2 * math.pi
        if 1.4 * math.pi < ang_pt < 2.1 * math.pi:
            if d_center < 132.0:
                continue
            
        # Exclude Laboratory (0, 200) region (radius 45m)
        if math.hypot(tx - 0.0, ty - 200.0) < 45.0:
            continue
            
        # Exclude Shop (180, 0) region (radius 45m)
        if math.hypot(tx - 180.0, ty - 0.0) < 45.0:
            continue
            
        if angle >= 0.0 and angle < math.pi / 2.0:
            if random.random() < 0.4:
                th = random.uniform(5.0, 8.0)
                tr = random.uniform(0.18, 0.28)
                p1 = (tx, ty, tz)
                p2 = (tx + random.uniform(-0.5, 0.5), ty + random.uniform(-0.5, 0.5), tz + th * 0.5)
                p3 = (p2[0] + random.uniform(-0.5, 0.5), p2[1] + random.uniform(-0.5, 0.5), tz + th)
                add_cylinder_between_points(verts, faces, face_mats, 4, p1, p2, tr, steps=6)
                add_cylinder_between_points(verts, faces, face_mats, 4, p2, p3, tr * 0.7, steps=6)
                
                add_sphere_ellipsoid(verts, faces, face_mats, 5, p3, (1.2, 1.2, 0.9), rings=3, segments=6)
                add_sphere_ellipsoid(verts, faces, face_mats, 5, (p3[0] - 0.6, p3[1], p3[2] - 0.4), (0.8, 0.8, 0.6), rings=3, segments=4)
                add_sphere_ellipsoid(verts, faces, face_mats, 5, (p3[0] + 0.6, p3[1], p3[2] - 0.4), (0.8, 0.8, 0.6), rings=3, segments=4)
            else:
                for b in range(3):
                    bx = tx + random.uniform(-0.5, 0.5)
                    by = ty + random.uniform(-0.5, 0.5)
                    bh = random.uniform(4.0, 7.0)
                    br = 0.07
                    num_b_segs = 6
                    dbz = bh / num_b_segs
                    for s in range(num_b_segs):
                        bp1 = (bx, by, tz + s * dbz)
                        bp2 = (bx, by, tz + (s + 1) * dbz)
                        add_cylinder_between_points(verts, faces, face_mats, 6, bp1, bp2, br, steps=5)
                        add_sphere_ellipsoid(verts, faces, face_mats, 6, bp2, (br * 1.3, br * 1.3, br * 0.4), rings=2, segments=5)
        
        elif angle >= math.pi / 2.0 and angle < math.pi:
            if random.random() < 0.5:
                th = random.uniform(6.5, 9.5)
                tr = random.uniform(0.3, 0.45)
                add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, tz), (tx, ty, tz + th * 0.5), tr, steps=6)
                bp1 = (tx, ty, tz + th * 0.5)
                bp2_l = (tx - 0.8, ty - 0.2, tz + th * 0.75)
                bp2_r = (tx + 0.8, ty + 0.2, tz + th * 0.75)
                add_cylinder_between_points(verts, faces, face_mats, 0, bp1, bp2_l, tr * 0.6, steps=5)
                add_cylinder_between_points(verts, faces, face_mats, 0, bp1, bp2_r, tr * 0.6, steps=5)
                
                add_sphere_ellipsoid(verts, faces, face_mats, 3, (tx, ty, tz + th), (2.0, 2.0, 1.5), rings=3, segments=6)
                add_sphere_ellipsoid(verts, faces, face_mats, 3, bp2_l, (1.2, 1.2, 1.0), rings=3, segments=4)
                add_sphere_ellipsoid(verts, faces, face_mats, 3, bp2_r, (1.2, 1.2, 1.0), rings=3, segments=4)
            else:
                th = random.uniform(8.0, 12.0)
                tr = random.uniform(0.2, 0.3)
                add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, tz), (tx, ty, tz + th), tr, steps=5)
                num_cones = 4
                for s in range(num_cones):
                    ch_start = th * (0.3 + 0.15 * s)
                    cw_bottom = 1.8 - 0.35 * s
                    add_sphere_ellipsoid(verts, faces, face_mats, 7, (tx, ty, tz + ch_start), (cw_bottom, cw_bottom, th * 0.12), rings=3, segments=5)
                    
        elif angle >= math.pi and angle < 3 * math.pi / 2.0:
            if random.random() < 0.6:
                th = random.uniform(7.0, 10.0)
                num_palm_segs = 8
                dbz = th / num_palm_segs
                curr_pos = (tx, ty, tz)
                tr_base = 0.22
                for s in range(num_palm_segs):
                    next_pos = (tx + math.sin(s*0.3)*0.8, ty + math.cos(s*0.2)*0.4, tz + (s+1)*dbz)
                    add_cylinder_between_points(verts, faces, face_mats, 0, curr_pos, next_pos, tr_base * (1.0 - s*0.06), steps=6)
                    add_sphere_ellipsoid(verts, faces, face_mats, 0, next_pos, (tr_base * 1.2, tr_base * 1.2, tr_base * 0.4), rings=2, segments=6)
                    curr_pos = next_pos
                for lf in range(8):
                    lang = lf * 2 * math.pi / 8
                    lx = curr_pos[0] + 1.8 * math.cos(lang)
                    ly = curr_pos[1] + 1.8 * math.sin(lang)
                    lz = curr_pos[2] - 0.6
                    add_cylinder_between_points(verts, faces, face_mats, 3, curr_pos, (lx, ly, lz), 0.03, steps=3)
            else:
                for lf in range(6):
                    lang = lf * 2 * math.pi / 6
                    lx = tx + 1.2 * math.cos(lang)
                    ly = ty + 1.2 * math.sin(lang)
                    lz = tz + 0.8
                    add_cylinder_between_points(verts, faces, face_mats, 3, (tx, ty, tz), (lx, ly, lz), 0.04, steps=3)
        else:
            if random.random() < 0.3:
                th = random.uniform(5.0, 7.0)
                tr = random.uniform(0.15, 0.22)
                add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, tz), (tx, ty, tz + th * 0.6), tr, steps=6)
                add_cylinder_between_points(verts, faces, face_mats, 1, (tx, ty, tz + th * 0.4), (tx, ty, tz + th * 0.7), tr * 0.6, steps=4)
                add_sphere_ellipsoid(verts, faces, face_mats, 2, (tx, ty, tz + th * 0.75), (th * 0.2, th * 0.2, th * 0.3), rings=3, segments=4)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_trunk)
    obj.data.materials.append(mat_core)
    obj.data.materials.append(mat_crystal)
    obj.data.materials.append(mat_greenery)
    obj.data.materials.append(mat_sakura_trunk)
    obj.data.materials.append(mat_sakura_blossom)
    obj.data.materials.append(mat_bamboo)
    obj.data.materials.append(mat_pine_canopy)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_park_ponds_and_bridges(name, mat_concrete, mat_water, mat_metal, mat_wood, mat_stone):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    steps = 48
    v_wat = len(verts)
    random.seed(1234)
    for i in range(steps + 1):
        ang = 1.45 * math.pi + (i / steps) * (0.6 * math.pi)
        r_mid = 115.0 + 8.0 * math.sin(ang * 5.0)
        r_min = r_mid - 7.0
        r_max = r_mid + 7.0
        
        px_in, py_in = get_stadium_point(ang, r_min, r_min + 43.0)
        px_out, py_out = get_stadium_point(ang, r_max, r_max + 43.0)
        p_in = (px_in, py_in, 0.05)
        p_out = (px_out, py_out, 0.05)
        verts.append(p_in)
        verts.append(p_out)
        
    for i in range(steps):
        v0 = v_wat + 2 * i
        v1 = v_wat + 2 * i + 1
        v2 = v_wat + 2 * (i + 1) + 1
        v3 = v_wat + 2 * (i + 1)
        faces.append((v0, v1, v2, v3))
        face_mats.append(1)
        
        p_in = verts[v0]
        r_size = random.uniform(0.35, 0.75)
        add_sphere_ellipsoid(verts, faces, face_mats, 4, p_in, (r_size, r_size, r_size * 0.8), rings=3, segments=4)
        
        p_out = verts[v1]
        r_size2 = random.uniform(0.35, 0.75)
        add_sphere_ellipsoid(verts, faces, face_mats, 4, p_out, (r_size2, r_size2, r_size2 * 0.8), rings=3, segments=4)
        
        p2_in = verts[v3]
        mx_in, my_in = (p_in[0] + p2_in[0])/2, (p_in[1] + p2_in[1])/2
        ang_in = math.atan2(p2_in[1] - p_in[1], p2_in[0] - p_in[0])
        dist_in = math.hypot(p2_in[0] - p_in[0], p2_in[1] - p_in[1])
        add_box(mx_in, my_in, p_in[2] + 0.1, dist_in + 0.1, 0.4, 0.3, 4, rz=ang_in)
        
        p2_out = verts[v2]
        mx_out, my_out = (p_out[0] + p2_out[0])/2, (p_out[1] + p2_out[1])/2
        ang_out = math.atan2(p2_out[1] - p_out[1], p2_out[0] - p_out[0])
        dist_out = math.hypot(p2_out[0] - p_out[0], p2_out[1] - p_out[1])
        add_box(mx_out, my_out, p_out[2] + 0.1, dist_out + 0.1, 0.4, 0.3, 4, rz=ang_out)
        
        if i in [8, 20, 32, 40]:
            dx = p_out[0] - p_in[0]
            dy = p_out[1] - p_in[1]
            dist_w = math.hypot(dx, dy)
            ux, uy = dx/dist_w, dy/dist_w
            bx = p_out[0] + ux * 1.5
            by = p_out[1] + uy * 1.5
            bz = get_terrain_height(bx, by)
            b_ang = math.atan2(uy, ux) + math.pi/2
            add_box(bx, by, bz + 0.45, 1.8, 0.6, 0.1, 3, rz=b_ang)
            cos_b, sin_b = math.cos(b_ang), math.sin(b_ang)
            for side_l in [-0.7, 0.7]:
                lx = bx + side_l * cos_b
                ly = by + side_l * sin_b
                add_box(lx, ly, bz + 0.2, 0.15, 0.45, 0.4, 2, rz=b_ang)
        
    bridge_ang = 1.75 * math.pi
    cos_ba = math.cos(bridge_ang)
    sin_ba = math.sin(bridge_ang)
    w = 4.5
    px = -sin_ba * (w/2)
    py = cos_ba * (w/2)
    
    v_br = len(verts)
    num_br_steps = 12
    for s in range(num_br_steps):
        t = s / (num_br_steps - 1)
        r = 100.0 + t * 30.0
        
        h = 0.15 + math.sin(t * math.pi) * 1.6
        cx, cy = get_stadium_point(bridge_ang, r, r + 43.0)
        verts.append((cx - px, cy - py, h))
        verts.append((cx + px, cy + py, h))
        
    for s in range(num_br_steps - 1):
        v0 = v_br + 2 * s
        v1 = v_br + 2 * s + 1
        v2 = v_br + 2 * (s + 1) + 1
        v3 = v_br + 2 * (s + 1)
        
        faces.append((v0, v1, v2, v3))
        face_mats.append(3)
        
        add_cylinder_between_points(verts, faces, face_mats, 0, verts[v0], verts[v3], 0.18, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, verts[v1], verts[v2], 0.18, steps=4)
        
        if s % 2 == 0:
            add_cylinder_between_points(verts, faces, face_mats, 2, verts[v0], (verts[v0][0], verts[v0][1], verts[v0][2] + 0.95), 0.04, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 2, verts[v1], (verts[v1][0], verts[v1][1], verts[v1][2] + 0.95), 0.04, steps=4)
            
    for s in range(num_br_steps - 1):
        v0 = v_br + 2 * s
        v1 = v_br + 2 * s + 1
        v2 = v_br + 2 * (s + 1) + 1
        v3 = v_br + 2 * (s + 1)
        
        p_left_start = (verts[v0][0], verts[v0][1], verts[v0][2] + 0.9)
        p_left_end = (verts[v3][0], verts[v3][1], verts[v3][2] + 0.9)
        p_right_start = (verts[v1][0], verts[v1][1], verts[v1][2] + 0.9)
        p_right_end = (verts[v2][0], verts[v2][1], verts[v2][2] + 0.9)
        
        add_cylinder_between_points(verts, faces, face_mats, 2, p_left_start, p_left_end, 0.035, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 2, p_right_start, p_right_end, 0.035, steps=3)
        
    # Koi feeding kiosk next to the South pond deck (wood index 3, metal index 2, concrete index 0)
    kx, ky = 65.0, -72.0
    kz = get_terrain_height(kx, ky)
    # 4 posts
    for dx_p in [-0.18, 0.18]:
        for dy_p in [-0.18, 0.18]:
            add_box(kx + dx_p, ky + dy_p, kz + 0.4, 0.05, 0.05, 0.8, 3)
    # Main dispenser cabinet box
    add_box(kx, ky, kz + 1.2, 0.5, 0.5, 0.8, 3)
    # Dispense tray
    add_box(kx, ky - 0.28, kz + 0.85, 0.2, 0.15, 0.05, 2)
    # Stepped roof
    add_box(kx, ky, kz + 1.62, 0.6, 0.6, 0.05, 3)
    add_box(kx, ky, kz + 1.66, 0.45, 0.45, 0.05, 3)
    add_box(kx, ky, kz + 1.70, 0.3, 0.3, 0.05, 3)
    # Front sign board
    add_box(kx, ky + 0.26, kz + 1.3, 0.35, 0.02, 0.25, 0)
    add_box(kx, ky + 0.27, kz + 1.3, 0.3, 0.01, 0.2, 2)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_water)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_stone)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_river_water(name, material_water):
    verts = []
    faces = []
    
    sub_steps = 12
    width = 18.0
    
    for i in range(len(RIVER_POINTS) - 1):
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        z1 = RIVER_Z[i]
        z2 = RIVER_Z[i+1]
        
        # Exclude segments inside the stadium plaza (radius < 105m)
        if math.hypot(x1, y1) < 105.0 or math.hypot(x2, y2) < 105.0:
            continue
            
        v_start = len(verts)
        for s in range(sub_steps + 1):
            t = s / sub_steps
            cx = x1 + t * (x2 - x1)
            cy = y1 + t * (y2 - y1)
            water_z = z1 + t * (z2 - z1)
            # Add subtle physical water ripples along the river current
            water_z += 0.04 * math.sin(cx * 0.3 + cy * 0.3)
            
            dx = x2 - x1
            dy = y2 - y1
            length = math.hypot(dx, dy)
            nx = -dy / length if length > 1e-3 else 0.0
            ny = dx / length if length > 1e-3 else 1.0
            
            verts.append((cx - (width/2) * nx, cy - (width/2) * ny, water_z))
            verts.append((cx + (width/2) * nx, cy + (width/2) * ny, water_z))
            
        for s in range(sub_steps):
            v0 = v_start + 2 * s
            v1 = v_start + 2 * s + 1
            v2 = v_start + 2 * (s + 1) + 1
            v3 = v_start + 2 * (s + 1)
            faces.append((v0, v1, v2, v3))
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    if material_water:
        obj.data.materials.append(material_water)
        
    return obj

def create_river_bridges(name, material_concrete, material_wood, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_gabion_block(bx, by, bz, lx, ly, lz, rz=0.0):
        inner_gap = 0.02
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        
        def add_box_local(cx, cy, cz, dlx, dly, dlz, mat_idx):
            v_start = len(verts)
            for dx, dy, dz in [(-dlx/2, -dly/2, -dlz/2), (dlx/2, -dly/2, -dlz/2), (dlx/2, dly/2, -dlz/2), (-dlx/2, dly/2, -dlz/2),
                               (-dlx/2, -dly/2, dlz/2), (dlx/2, -dly/2, dlz/2), (dlx/2, dly/2, dlz/2), (-dlx/2, dly/2, dlz/2)]:
                rx = dx * cos_z - dy * sin_z
                ry = dx * sin_z + dy * cos_z
                verts.append((cx + rx, cy + ry, cz + dz))
            faces.append((v_start + 0, v_start + 1, v_start + 5, v_start + 4))
            faces.append((v_start + 1, v_start + 2, v_start + 6, v_start + 5))
            faces.append((v_start + 2, v_start + 3, v_start + 7, v_start + 6))
            faces.append((v_start + 3, v_start + 0, v_start + 4, v_start + 7))
            faces.append((v_start + 0, v_start + 3, v_start + 2, v_start + 1))
            faces.append((v_start + 4, v_start + 5, v_start + 6, v_start + 7))
            for _ in range(6): face_mats.append(mat_idx)
            
        add_box_local(bx, by, bz, lx - inner_gap, ly - inner_gap, lz - inner_gap, 0)
        
        bar_t = 0.03
        for dx_f in [-lx/2, lx/2]:
            for dy_f in [-ly/2, ly/2]:
                add_box_local(bx + dx_f, by + dy_f, bz, bar_t, bar_t, lz, 2)
        for dy_f in [-ly/2, ly/2]:
            for dz_f in [-lz/2, lz/2]:
                add_box_local(bx, by + dy_f, bz + dz_f, lx, bar_t, bar_t, 2)
        for dx_f in [-lx/2, lx/2]:
            for dz_f in [-lz/2, lz/2]:
                add_box_local(bx + dx_f, by, bz + dz_f, bar_t, ly, bar_t, 2)

    def add_arched_bridge(bx, by, bz, length, width, rz=0.0):
        steps = 10
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        v_offset = len(verts)
        
        for s in range(steps):
            t = s / (steps - 1)
            dist = -length/2 + t * length
            h_deck = bz + math.sin(t * math.pi) * 1.5
            
            lx = dist
            ly = -width/2
            rx = dist
            ry = width/2
            
            rlx = lx * cos_z - ly * sin_z
            rly = lx * sin_z + ly * cos_z
            rrx = rx * cos_z - ry * sin_z
            rry = rx * sin_z + ry * cos_z
            
            verts.append((bx + rlx, by + rly, h_deck))
            verts.append((bx + rrx, by + rry, h_deck))
            
        for s in range(steps - 1):
            v0 = v_offset + 2 * s
            v1 = v_offset + 2 * s + 1
            v2 = v_offset + 2 * (s + 1) + 1
            v3 = v_offset + 2 * (s + 1)
            faces.append((v0, v1, v2, v3))
            face_mats.append(1)
            
            p1 = verts[v0]
            p2 = verts[v1]
            p3 = verts[v2]
            p4 = verts[v3]
            add_cylinder_between_points(verts, faces, face_mats, 0, (p1[0], p1[1], p1[2] - 0.1), (p4[0], p4[1], p4[2] - 0.1), 0.15, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 0, (p2[0], p2[1], p2[2] - 0.1), (p3[0], p3[1], p3[2] - 0.1), 0.15, steps=4)
            
            if s % 2 == 0:
                add_cylinder_between_points(verts, faces, face_mats, 2, p1, (p1[0], p1[1], p1[2] + 0.95), 0.04, steps=4)
                add_cylinder_between_points(verts, faces, face_mats, 2, p2, (p2[0], p2[1], p2[2] + 0.95), 0.04, steps=4)
                
            h_left_curr = (p1[0], p1[1], p1[2] + 0.9)
            h_left_next = (p4[0], p4[1], p4[2] + 0.9)
            h_right_curr = (p2[0], p2[1], p2[2] + 0.9)
            h_right_next = (p3[0], p3[1], p3[2] + 0.9)
            add_cylinder_between_points(verts, faces, face_mats, 2, h_left_curr, h_left_next, 0.03, steps=3)
            add_cylinder_between_points(verts, faces, face_mats, 2, h_right_curr, h_right_next, 0.03, steps=3)
            
    def add_bridge_entrance_pad(bx, by, bz, length, width, rz=0.0):
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for side in [-1, 1]:
            d_mid = side * (length / 2 + 1.0)
            px = bx + d_mid * cos_z
            py = by + d_mid * sin_z
            pz = get_terrain_height(px, py)
            
            v_off = len(verts)
            lx, ly, lz = 2.0, width, 0.2
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = dx * cos_z - dy * sin_z
                ry = dx * sin_z + dy * cos_z
                verts.append((px + rx, py + ry, pz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(0)
            
            for side_y in [-1, 1]:
                bx_b = px + (0.5 * cos_z - side_y * (width/2 + 0.3) * sin_z)
                by_b = py + (0.5 * sin_z + side_y * (width/2 + 0.3) * cos_z)
                add_cylinder_between_points(verts, faces, face_mats, 2, (bx_b, by_b, pz), (bx_b, by_b, pz + 0.95), 0.08, steps=4)
                
    # West Bridge (crossing at y = 0, x = -125)
    add_arched_bridge(-125.0, 0.0, -0.5, 26.0, 6.0, rz=0.0)
    add_bridge_entrance_pad(-125.0, 0.0, -0.5, 26.0, 6.0, rz=0.0)
    
    # Flanking gabion retaining walls for West Bridge
    for side_x in [-139.0, -111.0]:
        for side_y in [-3.6, 3.6]:
            bz_g = get_terrain_height(side_x, side_y)
            # Level 1
            add_gabion_block(side_x, side_y, bz_g + 0.4, 1.6, 0.6, 0.8, rz=0.0)
            # Level 2 (stacked)
            add_gabion_block(side_x, side_y, bz_g + 1.0, 1.2, 0.5, 0.6, rz=0.0)
    
    # North Bridge (crossing at x = -125, y = 200)
    add_arched_bridge(-125.0, 200.0, 1.8, 26.0, 6.0, rz=0.0)
    add_bridge_entrance_pad(-125.0, 200.0, 1.8, 26.0, 6.0, rz=0.0)
    
    # South Bridge (crossing at x = -125, y = -232)
    add_arched_bridge(-125.0, -232.0, -3.1, 26.0, 6.0, rz=0.0)
    add_bridge_entrance_pad(-125.0, -232.0, -3.1, 26.0, 6.0, rz=0.0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_river_rocks(name, material_stone):
    verts = []
    faces = []
    face_mats = []
    
    random.seed(42)
    sub_steps = 15
    for i in range(len(RIVER_POINTS) - 1):
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        
        # Exclude segments inside the stadium plaza (radius < 105m)
        if math.hypot(x1, y1) < 105.0 or math.hypot(x2, y2) < 105.0:
            continue
            
        dx = x2 - x1
        dy = y2 - y1
        length = math.hypot(dx, dy)
        if length < 1e-3: continue
        nx = -dy / length
        ny = dx / length
        
        for s in range(sub_steps):
            t = s / sub_steps
            cx = x1 + t * (x2 - x1)
            cy = y1 + t * (y2 - y1)
            
            side = random.choice([-1.0, 1.0])
            offset_dist = random.uniform(9.5, 11.5)
            rx = cx + side * offset_dist * nx
            ry = cy + side * offset_dist * ny
            rz = get_terrain_height(rx, ry)
            
            sx = random.uniform(0.35, 1.2)
            sy = random.uniform(0.35, 1.2)
            sz = random.uniform(0.25, 0.9)
            
            add_sphere_ellipsoid(verts, faces, face_mats, 0, (rx, ry, rz), (sx, sy, sz), rings=3, segments=4)
            
        # Add submerged riverbed boulders and pebbles
        for s in range(sub_steps):
            if s % 3 == 0:
                t = s / sub_steps
                cx = x1 + t * (x2 - x1)
                cy = y1 + t * (y2 - y1)
                cz_water = RIVER_Z[i] + t * (RIVER_Z[i+1] - RIVER_Z[i])
                
                # Random location within the 18m width of the riverbed (between -6.0 and 6.0 of center)
                offset_w = random.uniform(-6.0, 6.0)
                rx = cx + offset_w * nx
                ry = cy + offset_w * ny
                # Placed on the bottom of the riverbed (which is 2m below water Z)
                rz = cz_water - 1.85 + random.uniform(-0.1, 0.1)
                
                # Boulders & pebbles sizes
                sx = random.uniform(0.4, 1.5)
                sy = random.uniform(0.4, 1.5)
                sz = random.uniform(0.25, 0.8)
                add_sphere_ellipsoid(verts, faces, face_mats, 0, (rx, ry, rz), (sx, sy, sz), rings=3, segments=4)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_stone)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_river_flora(name, material_greenery, material_water):
    verts = []
    faces = []
    face_mats = []
    
    random.seed(99)
    sub_steps = 15
    for i in range(len(RIVER_POINTS) - 1):
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        
        # Exclude segments inside the stadium plaza (radius < 105m)
        if math.hypot(x1, y1) < 105.0 or math.hypot(x2, y2) < 105.0:
            continue
            
        dx = x2 - x1
        dy = y2 - y1
        length = math.hypot(dx, dy)
        if length < 1e-3: continue
        nx = -dy / length
        ny = dx / length
        
        for s in range(sub_steps):
            t = s / sub_steps
            cx = x1 + t * (x2 - x1)
            cy = y1 + t * (y2 - y1)
            
            if random.random() < 0.35:
                offset = random.uniform(-6.0, 6.0)
                lx = cx + offset * nx
                ly = cy + offset * ny
                lz = RIVER_Z[i] + t * (RIVER_Z[i+1] - RIVER_Z[i]) - 0.05
                
                v_disc = len(verts)
                verts.append((lx, ly, lz))
                for theta_idx in range(6):
                    theta = theta_idx * 2 * math.pi / 6
                    verts.append((lx + 0.6 * math.cos(theta), ly + 0.6 * math.sin(theta), lz))
                for theta_idx in range(6):
                    nt = (theta_idx + 1) % 6
                    faces.append((v_disc, v_disc + 1 + theta_idx, v_disc + 1 + nt))
                    face_mats.append(0)
                    
            if random.random() < 0.55:
                side = random.choice([-1.0, 1.0])
                offset = side * random.uniform(9.0, 9.3)
                rx = cx + offset * nx
                ry = cy + offset * ny
                rz = get_terrain_height(rx, ry)
                
                h_reed = random.uniform(1.2, 2.0)
                add_cylinder_between_points(verts, faces, face_mats, 0, (rx, ry, rz), (rx, ry, rz + h_reed), 0.04, steps=3)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_greenery)
    obj.data.materials.append(material_water)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_monorail_station(name, material_concrete, material_metal, material_glass, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx = 180.0
    cy = -35.0
    cz = 12.0
    
    add_box(cx, cy, cz - 0.15, 22.0, 4.0, 0.3, 0)
    
    for px in [cx - 8.0, cx + 8.0]:
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, cy, 0.5), (px, cy, cz - 0.3), 0.5, steps=5)
        
    add_box(cx, cy - 1.9, cz + 0.6, 22.0, 0.08, 1.2, 2)
    add_box(cx, cy + 1.9, cz + 0.6, 22.0, 0.08, 1.2, 2)
    for mx in range(-10, 11, 4):
        add_box(cx + mx, cy - 1.9, cz + 0.6, 0.15, 0.15, 1.2, 1)
        add_box(cx + mx, cy + 1.9, cz + 0.6, 0.15, 0.15, 1.2, 1)
        
    add_box(cx, cy, cz + 2.8, 22.4, 4.2, 0.1, 1)
    for px in [cx - 6.0, cx + 6.0]:
        add_cylinder_between_points(verts, faces, face_mats, 1, (px, cy, cz), (px, cy, cz + 2.8), 0.1, steps=4)
        
    num_steps = 24
    step_w = 2.0
    step_d = 0.4
    step_h = cz / num_steps
    for s in range(num_steps):
        sz = s * step_h
        sy = cy + 2.0 + s * 0.5
        add_box(cx - 10.0, sy, sz + step_h/2, step_w, step_d, step_h, 0)
        
    add_box(cx, cy - 1.85, cz + 1.5, 2.4, 0.05, 1.0, 3)
    add_box(cx, cy - 1.88, cz + 1.5, 2.2, 0.01, 0.9, 4)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_light)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_stadium_detailing(name, material_metal, material_light, material_concrete, material_tartan, material_wood, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    # 1. Media Press Desks in the tribune
    for i in range(4):
        ang = math.pi * (0.84 + 0.04 * i)
        cx, cy = get_stadium_point(ang, 64.0, 107.0)
        cz = 9.0
        p1_x, p1_y = get_stadium_point(ang - 0.005, 64.0, 107.0)
        p2_x, p2_y = get_stadium_point(ang + 0.005, 64.0, 107.0)
        rot_z = math.atan2(p2_y - p1_y, p2_x - p1_x)
        c_r = math.cos(rot_z)
        s_r = math.sin(rot_z)
        
        def add_desk_box(lx, ly, lz, sx, sy, sz, mat):
            v_off = len(verts)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx_v = (sx + dx) * c_r - (sy + dy) * s_r
                ry_v = (sx + dx) * s_r + (sy + dy) * c_r
                verts.append((cx + rx_v, cy + ry_v, cz + sz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_desk_box(1.5, 0.6, 0.05, 0.0, 0.0, 0.76, 4)
        add_desk_box(0.04, 0.5, 0.72, -0.65, 0.0, 0.36, 0)
        add_desk_box(0.04, 0.5, 0.72, 0.65, 0.0, 0.36, 0)
        add_desk_box(1.2, 0.04, 0.04, 0.0, 0.0, 0.2, 0)
        add_desk_box(0.3, 0.22, 0.02, -0.2, -0.1, 0.795, 0)
        add_desk_box(0.3, 0.02, 0.22, -0.2, 0.0, 0.895, 0)
        add_desk_box(0.28, 0.005, 0.2, -0.2, -0.01, 0.895, 1)
        add_desk_box(0.1, 0.1, 0.15, 0.2, 0.15, 0.86, 0)
        add_desk_box(0.4, 0.04, 0.3, 0.2, 0.15, 1.05, 0)
        add_desk_box(0.38, 0.005, 0.28, 0.2, 0.13, 1.05, 1)
        add_desk_box(0.06, 0.06, 0.02, 0.0, 0.0, 0.795, 0)
        add_desk_box(0.015, 0.015, 0.2, 0.0, -0.05, 0.895, 0)
        add_desk_box(0.03, 0.03, 0.04, 0.0, -0.1, 0.995, 0)

    # 2. Groundskeeper Line-marking Cart
    cart_x, cart_y = 5.0, -52.0
    cart_z = 0.05
    add_box(cart_x, cart_y, cart_z + 0.15, 0.5, 0.8, 0.08, 0)
    add_box(cart_x, cart_y - 0.25, cart_z + 0.08, 0.5, 0.03, 0.03, 0)
    add_box(cart_x, cart_y + 0.25, cart_z + 0.08, 0.5, 0.03, 0.03, 0)
    add_box(cart_x - 0.27, cart_y - 0.25, cart_z + 0.08, 0.04, 0.16, 0.16, 0)
    add_box(cart_x + 0.27, cart_y - 0.25, cart_z + 0.08, 0.04, 0.16, 0.16, 0)
    add_box(cart_x - 0.27, cart_y + 0.25, cart_z + 0.08, 0.04, 0.16, 0.16, 0)
    add_box(cart_x + 0.27, cart_y + 0.25, cart_z + 0.08, 0.04, 0.16, 0.16, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cart_x, cart_y, cart_z + 0.2), (cart_x, cart_y, cart_z + 0.54), 0.18, steps=6)
    add_box(cart_x, cart_y, cart_z + 0.53, 0.32, 0.32, 0.02, 5)
    add_box(cart_x, cart_y + 0.45, cart_z + 0.1, 0.12, 0.12, 0.12, 0)
    add_box(cart_x, cart_y + 0.5, cart_z + 0.05, 0.08, 0.08, 0.08, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cart_x - 0.2, cart_y - 0.35, cart_z + 0.2), (cart_x - 0.2, cart_y - 0.65, cart_z + 0.8), 0.02, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cart_x + 0.2, cart_y - 0.35, cart_z + 0.2), (cart_x + 0.2, cart_y - 0.65, cart_z + 0.8), 0.02, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cart_x - 0.2, cart_y - 0.65, cart_z + 0.8), (cart_x + 0.2, cart_y - 0.65, cart_z + 0.8), 0.02, steps=4)

    for i in range(24):
        ang = i * 2 * math.pi / 24
        bx = 135.0 * math.cos(ang)
        by = 135.0 * math.sin(ang)
        bz = get_terrain_height(bx, by)
        add_box(bx, by, bz + 0.4, 0.15, 0.15, 0.8, 0)
        add_box(bx, by, bz + 0.7, 0.16, 0.16, 0.08, 1)
        
    for i in range(15):
        cx = -160.0 - i * 3.0
        cy = -12.0
        add_box(cx, cy, 0.1, 0.2, 0.2, 0.2, 3)
        
    # 3. Aerial Spidercam Rigging System
    corners = [
        (45.0, 75.0, 21.0),
        (-45.0, 75.0, 21.0),
        (-45.0, -75.0, 21.0),
        (45.0, -75.0, 21.0)
    ]
    pod_pos = (0.0, 10.0, 12.0)
    
    # Pod gimbal housing
    add_box(pod_pos[0], pod_pos[1], pod_pos[2], 0.6, 0.6, 0.6, 0)
    add_box(pod_pos[0], pod_pos[1] + 0.25, pod_pos[2] - 0.15, 0.3, 0.3, 0.3, 0)
    add_box(pod_pos[0], pod_pos[1] + 0.4, pod_pos[2] - 0.15, 0.15, 0.04, 0.15, 1) # Glowing tally light
    
    for c_idx, corner in enumerate(corners):
        # Anchor box at stadium rim
        add_box(corner[0], corner[1], corner[2], 0.4, 0.4, 0.4, 0)
        # Steel suspension cables
        add_cylinder_between_points(verts, faces, face_mats, 0, corner, pod_pos, 0.015, steps=3)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)    # 0
    obj.data.materials.append(material_light)    # 1
    obj.data.materials.append(material_concrete) # 2
    obj.data.materials.append(material_tartan)    # 3
    obj.data.materials.append(material_wood)      # 4
    obj.data.materials.append(material_lines)     # 5
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_scenic_overlook(name, material_concrete, material_wood, material_metal, material_glass, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = -140.0, -140.0
    cz = get_terrain_height(cx, cy)
    
    v_plat = len(verts)
    steps = 16
    for s in range(steps):
        ang = s * 2 * math.pi / steps
        tx = cx + 8.0 * math.cos(ang)
        ty = cy + 8.0 * math.sin(ang)
        lz = get_terrain_height(tx, ty)
        verts.append((tx, ty, cz))
        # Solid retaining foundation extending 5m below the sloped ground
        verts.append((tx, ty, min(cz - 0.4, lz - 5.0)))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_plat + 2*s, v_plat + 2*ns, v_plat + 2*ns + 1, v_plat + 2*s + 1))
        face_mats.append(0)
    v_cap = len(verts)
    verts.append((cx, cy, cz))
    for s in range(steps):
        ang = s * 2 * math.pi / steps
        verts.append((cx + 8.0 * math.cos(ang), cy + 8.0 * math.sin(ang), cz))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_cap, v_cap + 1 + s, v_cap + 1 + ns))
        face_mats.append(0)
        
    # Extend central column 6 meters deeper into the hill
    add_box(cx, cy, cz + 5.75 - 3.0, 2.6, 2.6, 11.5 + 6.0, 0)
    add_box(cx + 1.31, cy, cz + 1.2, 0.02, 1.2, 2.2, 3)
    add_box(cx + 1.31, cy, cz + 6.2, 0.02, 1.2, 2.2, 3)
    
    v_plat2 = len(verts)
    for s in range(steps):
        ang = s * 2 * math.pi / steps
        verts.append((cx + 6.0 * math.cos(ang), cy + 6.0 * math.sin(ang), cz + 5.0))
        verts.append((cx + 6.0 * math.cos(ang), cy + 6.0 * math.sin(ang), cz + 4.7))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_plat2 + 2*s, v_plat2 + 2*ns, v_plat2 + 2*ns + 1, v_plat2 + 2*s + 1))
        face_mats.append(0)
    v_cap2 = len(verts)
    verts.append((cx, cy, cz + 5.0))
    for s in range(steps):
        ang = s * 2 * math.pi / steps
        verts.append((cx + 6.0 * math.cos(ang), cy + 6.0 * math.sin(ang), cz + 5.0))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_cap2, v_cap2 + 1 + s, v_cap2 + 1 + ns))
        face_mats.append(0)
        
    for i in range(6):
        ang = i * 2 * math.pi / 6
        tx = cx + 7.0 * math.cos(ang)
        ty = cy + 7.0 * math.sin(ang)
        lz = get_terrain_height(tx, ty)
        # Ground column base to local sloped terrain
        p_base = (tx, ty, lz)
        p_upper = (cx + 5.0 * math.cos(ang), cy + 5.0 * math.sin(ang), cz + 4.7)
        add_cylinder_between_points(verts, faces, face_mats, 2, p_base, p_upper, 0.16, steps=4)
        
    add_box(cx, cy, cz + 8.5, 6.2, 6.2, 0.15, 2)
    v_roof = len(verts)
    for s in range(steps):
        ang = s * 2 * math.pi / steps
        verts.append((cx + 5.5 * math.cos(ang), cy + 5.5 * math.sin(ang), cz + 8.5))
        verts.append((cx + 3.0 * math.cos(ang), cy + 3.0 * math.sin(ang), cz + 9.5))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_roof + 2*s, v_roof + 2*ns, v_roof + 2*ns + 1, v_roof + 2*s + 1))
        face_mats.append(3)
        
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx, cy, cz + 9.5), (cx, cy, cz + 12.0), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 1.35, cy - 1.35, cz), (cx - 1.35, cy - 1.35, cz + 11.5), 0.02, steps=4)
        
    for s in range(steps):
        ang = (s + 0.5) * 2 * math.pi / steps
        rx = cx + 7.8 * math.cos(ang)
        ry = cy + 7.8 * math.sin(ang)
        add_box(rx, ry, cz + 0.55, 0.08, 2.8, 1.1, 3, rz=ang + math.pi/2)
        ang_p = s * 2 * math.pi / steps
        px = cx + 7.85 * math.cos(ang_p)
        py = cy + 7.85 * math.sin(ang_p)
        add_box(px, py, cz + 0.6, 0.12, 0.12, 1.2, 2)
    for s in range(steps):
        ang = (s + 0.5) * 2 * math.pi / steps
        rx = cx + 5.8 * math.cos(ang)
        ry = cy + 5.8 * math.sin(ang)
        add_box(rx, ry, cz + 5.55, 0.08, 2.0, 1.1, 3, rz=ang + math.pi/2)
        ang_p = s * 2 * math.pi / steps
        px = cx + 5.85 * math.cos(ang_p)
        py = cy + 5.85 * math.sin(ang_p)
        add_box(px, py, cz + 5.6, 0.1, 0.1, 1.2, 2)
        
    num_spiral_steps = 18
    for i in range(num_spiral_steps):
        ang = i * 1.5 * math.pi / num_spiral_steps
        sh_z = cz + (i / num_spiral_steps) * 5.0
        sx = cx + 2.1 * math.cos(ang)
        sy = cy + 2.1 * math.sin(ang)
        add_box(sx, sy, sh_z, 1.2, 0.5, 0.15, 0, rz=ang + math.pi/2)
        
    # Upper spiral staircase from deck 2 to deck 3
    num_upper_steps = 14
    for i in range(num_upper_steps):
        ang = math.pi + i * 1.5 * math.pi / num_upper_steps
        sh_z = cz + 5.0 + (i / num_upper_steps) * 3.5
        sx = cx + 2.1 * math.cos(ang)
        sy = cy + 2.1 * math.sin(ang)
        add_box(sx, sy, sh_z, 1.2, 0.5, 0.15, 0, rz=ang + math.pi/2)
        
    for a in range(-2, 3):
        ang = a * 0.5 + math.pi
        bx = cx + 6.0 * math.cos(ang)
        by = cy + 6.0 * math.sin(ang)
        add_box(bx, by, cz + 0.25, 0.6, 1.2, 0.5, 1, rz=ang + math.pi/2)
    for a in range(-2, 3):
        ang = a * 0.5 + math.pi
        bx = cx + 4.2 * math.cos(ang)
        by = cy + 4.2 * math.sin(ang)
        add_box(bx, by, cz + 5.25, 0.5, 1.0, 0.5, 1, rz=ang + math.pi/2)
        
    add_box(cx, cy, cz + 4.65, 10.0, 10.0, 0.05, 4)
    add_box(cx, cy, cz + 8.4, 5.0, 5.0, 0.05, 4)
    
    # Winding stairs from the lookout platform down to the 180m loop path
    prev_h_pt = None
    step_idx = 0
    radius_step = 8.0
    while True:
        ang_step = math.radians(45) + (step_idx * 0.08)
        sx = cx + radius_step * math.cos(ang_step)
        sy = cy + radius_step * math.sin(ang_step)
        
        # Calculate step height: step-by-step descent from cz down to terrain
        sz = cz - (step_idx * 0.16)
        g_z = get_terrain_height(sx, sy)
        if sz <= g_z + 0.1:
            sz = g_z + 0.1
            
        dist_stadium = math.hypot(sx, sy)
        
        # Stop once we cross the 180m loop path and have landed on the ground
        if dist_stadium < 182.0 and sz <= g_z + 0.15:
            break
            
        add_box(sx, sy, sz, 2.2, 0.65, 0.2, 0, rz=ang_step + math.pi/2)
        
        # Outer safety handrail anchored to step height
        hx = cx + (radius_step + 1.0) * math.cos(ang_step)
        hy = cy + (radius_step + 1.0) * math.sin(ang_step)
        hz = sz + 0.9
        curr_h_pt = (hx, hy, hz)
        if step_idx % 3 == 0:
            add_cylinder_between_points(verts, faces, face_mats, 2, (hx, hy, hz - 0.9), (hx, hy, hz), 0.03, steps=4)
        if prev_h_pt:
            add_cylinder_between_points(verts, faces, face_mats, 2, prev_h_pt, curr_h_pt, 0.025, steps=3)
        prev_h_pt = curr_h_pt
        
        step_idx += 1
        radius_step += 0.32
        if step_idx > 220:
            break
        
    # Phase 7: SW Scenic Overlook Tourist Telescope
    tel_x, tel_y = cx - 6.8, cy - 3.0
    tel_z = cz
    tel_rz = math.radians(225) # pointing SW
    
    # 1. Base plate (index 2 - metal)
    add_box(tel_x, tel_y, tel_z + 0.02, 0.4, 0.4, 0.04, 2)
    # 2. Main vertical post (index 2 - metal)
    add_cylinder_between_points(verts, faces, face_mats, 2, (tel_x, tel_y, tel_z + 0.04), (tel_x, tel_y, tel_z + 1.25), 0.04, steps=4)
    # 3. Yoke / Swivel bracket (index 2 - metal)
    add_box(tel_x, tel_y, tel_z + 1.3, 0.16, 0.16, 0.1, 2, rz=tel_rz)
    # 4. Telescope barrels (index 2 - metal) - tilted SW and slightly up
    cos_t, sin_t = math.cos(tel_rz), math.sin(tel_rz)
    for dy in [-0.06, 0.06]:
        bx1 = tel_x - 0.2 * cos_t + dy * -sin_t
        by1 = tel_y - 0.2 * sin_t + dy * cos_t
        bz1 = tel_z + 1.4 - 0.07
        
        bx2 = tel_x + 0.2 * cos_t + dy * -sin_t
        by2 = tel_y + 0.2 * sin_t + dy * cos_t
        bz2 = tel_z + 1.4 + 0.07
        
        add_cylinder_between_points(verts, faces, face_mats, 2, (bx1, by1, bz1), (bx2, by2, bz2), 0.035, steps=4)
        # Glass lens on front (index 3 - glass)
        add_cylinder_between_points(verts, faces, face_mats, 3, (bx2, by2, bz2), (bx2 + 0.01 * cos_t, by2 + 0.01 * sin_t, bz2 + 0.0035), 0.03, steps=4)
        
    # 5. Wooden step stool for shorter visitors (index 1 - wood)
    add_box(tel_x - 0.35 * cos_t, tel_y - 0.35 * sin_t, tel_z + 0.15, 0.35, 0.35, 0.3, 1, rz=tel_rz)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_light)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_river_weir(name, material_concrete, material_water, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    # Find position and angle at t = 0.62 on the river curve
    pts = [(-120.0, 300.0, 3.0), (-125.0, 150.0, 1.25), (-125.0, 0.0, -0.5), (-125.0, -150.0, -2.25), (-120.0, -300.0, -4.0)]
    t = 0.62
    b0 = (1 - t)**4
    b1 = 4 * (1 - t)**3 * t
    b2 = 6 * (1 - t)**2 * t**2
    b3 = 4 * (1 - t) * t**3
    b4 = t**4
    cx = b0 * pts[0][0] + b1 * pts[1][0] + b2 * pts[2][0] + b3 * pts[3][0] + b4 * pts[4][0]
    cy = b0 * pts[0][1] + b1 * pts[1][1] + b2 * pts[2][1] + b3 * pts[3][1] + b4 * pts[4][1]
    cz = b0 * pts[0][2] + b1 * pts[1][2] + b2 * pts[2][2] + b3 * pts[3][2] + b4 * pts[4][2]
    
    t2 = t + 0.01
    b0_2 = (1 - t2)**4
    b1_2 = 4 * (1 - t2)**3 * t2
    b2_2 = 6 * (1 - t2)**2 * t2**2
    b3_2 = 4 * (1 - t2) * t2**3
    b4_2 = t2**4
    cx2 = b0_2 * pts[0][0] + b1_2 * pts[1][0] + b2_2 * pts[2][0] + b3_2 * pts[3][0] + b4_2 * pts[4][0]
    cy2 = b0_2 * pts[0][1] + b1_2 * pts[1][1] + b2_2 * pts[2][1] + b3_2 * pts[3][1] + b4_2 * pts[4][1]
    
    dx = cx2 - cx
    dy = cy2 - cy
    ang_weir = math.atan2(dy, dx) + math.pi/2
    
    # Concrete steps for the weir structure (width 22m to anchor in banks)
    add_box(cx, cy, cz - 1.2, 22.0, 1.2, 1.6, 0, rz=ang_weir)
    add_box(cx + 0.8 * math.cos(ang_weir + math.pi/2), cy + 0.8 * math.sin(ang_weir + math.pi/2), cz - 0.8, 22.0, 1.2, 1.0, 0, rz=ang_weir)
    add_box(cx + 1.6 * math.cos(ang_weir + math.pi/2), cy + 1.6 * math.sin(ang_weir + math.pi/2), cz - 0.5, 22.0, 1.2, 0.6, 0, rz=ang_weir)
    
    # Water slab for the weir waterfall flow
    add_box(cx + 0.8 * math.cos(ang_weir + math.pi/2), cy + 0.8 * math.sin(ang_weir + math.pi/2), cz - 0.48, 21.6, 2.5, 0.05, 1, rz=ang_weir)
    
    # White water splash froth / foam blocks at the bottom of the weir steps
    cos_flow = math.cos(ang_weir + math.pi/2)
    sin_flow = math.sin(ang_weir + math.pi/2)
    for step_idx in [0, 1, 2]:
        dist_y = step_idx * 0.8 + 0.6
        height_z = cz - 0.4 - step_idx * 0.3
        for offset_x in range(-9, 10, 2):
            bx = cx + dist_y * cos_flow + offset_x * math.cos(ang_weir)
            by = cy + dist_y * sin_flow + offset_x * math.sin(ang_weir)
            # Add slightly randomized froth blocks using material_light
            add_box(bx, by, height_z, 1.6, 0.4, 0.15, 2, rz=ang_weir)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_water)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_park_amenities(name, material_metal, material_concrete, material_light, material_neon):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    original_locations = [
        (-118.0, 98.0, math.radians(-45)), (118.0, 98.0, math.radians(45)),
        (-118.0, -98.0, math.radians(-135)), (118.0, -98.0, math.radians(135))
    ]
    
    locations = []
    for vx_org, vy_org, vrz in original_locations:
        vx = vx_org * cos_t - vy_org * sin_t + dx
        vy = vx_org * sin_t + vy_org * cos_t + dy
        vrz_s = vrz + theta
        locations.append((vx, vy, vrz_s))
        
    for vx, vy, vrz in locations:
        vz = get_terrain_height(vx, vy)
        
        add_box(vx + 0.8 * math.cos(vrz + math.pi/2), vy + 0.8 * math.sin(vrz + math.pi/2), vz + 0.05, 1.4, 1.0, 0.1, 1, rz=vrz)
        add_box(vx + 0.8 * math.cos(vrz + math.pi/2), vy + 0.8 * math.sin(vrz + math.pi/2), vz + 1.1, 1.0, 0.7, 2.0, 0, rz=vrz)
        add_box(vx + 0.8 * math.cos(vrz + math.pi/2), vy + 0.8 * math.sin(vrz + math.pi/2) - 0.36, vz + 1.3, 0.6, 0.02, 1.0, 3, rz=vrz)
        add_box(vx + 0.8 * math.cos(vrz + math.pi/2) + 0.35, vy + 0.8 * math.sin(vrz + math.pi/2) - 0.36, vz + 1.6, 0.08, 0.02, 0.15, 2, rz=vrz)
        
        cx_c = vx + 0.8 * math.cos(vrz + math.pi/2) - 0.4 * math.sin(vrz)
        cy_c = vy + 0.8 * math.sin(vrz + math.pi/2) + 0.4 * math.cos(vrz)
        add_cylinder_between_points(verts, faces, face_mats, 0, (cx_c, cy_c, vz), (cx_c, cy_c + 0.2, vz + 0.5), 0.04, steps=4)
        
        bx = vx + 0.8 * math.cos(vrz - math.pi/2)
        by = vy + 0.8 * math.sin(vrz - math.pi/2)
        add_box(bx, by, vz + 0.5, 0.6, 0.6, 1.0, 1, rz=vrz)
        add_box(bx, by, vz + 1.02, 0.58, 0.58, 0.08, 0, rz=vrz)
        
        hx = vx - 1.5 * math.cos(vrz)
        hy = vy - 1.5 * math.sin(vrz)
        hz = get_terrain_height(hx, hy)
        add_box(hx, hy, hz + 0.05, 0.6, 0.6, 0.1, 1)
        add_box(hx, hy, hz + 0.5, 0.22, 0.22, 0.8, 3)
        add_box(hx, hy, hz + 0.9, 0.26, 0.26, 0.1, 0)
        add_box(hx + 0.12, hy, hz + 0.6, 0.1, 0.1, 0.15, 0)
        add_box(hx - 0.12, hy, hz + 0.6, 0.1, 0.1, 0.15, 0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_monorail_train(name, material_metal, material_glass, material_light):
    verts = []
    faces = []
    face_mats = []
    
    tx, ty, tz = 70.0, -121.24, 6.0
    rz = math.pi / 6
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz_loc=0.0):
        v_off = len(verts)
        tot_rz = rz + rz_loc
        cos_z, sin_z = math.cos(tot_rz), math.sin(tot_rz)
        cos_g, sin_g = math.cos(rz), math.sin(rz)
        g_x = tx + bx * cos_g - by * sin_g
        g_y = ty + bx * sin_g + by * cos_g
        g_z = tz + bz
        
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((g_x + rx, g_y + ry, g_z + dz))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    for cx in [-7.0, 7.0]:
        add_box(cx, 0.0, 1.8, 13.0, 3.0, 3.2, 0)
        add_box(cx, -1.51, 1.8, 10.0, 0.02, 1.2, 1)
        add_box(cx, 1.51, 1.8, 10.0, 0.02, 1.2, 1)
        add_box(cx, 0.0, 0.15, 8.0, 1.8, 0.3, 2)
        
    add_box(0.0, 0.0, 1.8, 1.5, 2.6, 2.8, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_light)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_warmup_stadium_props(name, material_metal, material_concrete, material_tartan, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    for ly in [-15.0, -10.0, -5.0, 0.0]:
        bx = -130.0
        bz = 0.05
        add_box(bx, ly, bz, 0.8, 0.12, 0.04, 0)
        add_box(bx - 0.2, ly - 0.08, bz + 0.08, 0.15, 0.1, 0.1, 2)
        add_box(bx + 0.1, ly + 0.08, bz + 0.08, 0.15, 0.1, 0.1, 2)
        
    for hx, hy in [(-160.0, -20.0), (-160.0, 20.0), (-200.0, -20.0), (-200.0, 20.0)]:
        add_cylinder_between_points(verts, faces, face_mats, 0, (hx, hy - 0.6, 0.05), (hx, hy - 0.6, 1.0), 0.03, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (hx, hy + 0.6, 0.05), (hx, hy + 0.6, 1.0), 0.03, steps=4)
        add_box(hx + 0.2, hy - 0.6, 0.05, 0.5, 0.06, 0.04, 0)
        add_box(hx + 0.2, hy + 0.6, 0.05, 0.5, 0.06, 0.04, 0)
        add_box(hx, hy, 1.0, 0.04, 1.2, 0.15, 3)
        
    rx, ry = -180.0, -10.0
    add_box(rx, ry, 0.1, 1.5, 0.8, 0.1, 1)
    add_cylinder_between_points(verts, faces, face_mats, 0, (rx - 0.6, ry, 0.1), (rx - 0.6, ry, 1.2), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (rx + 0.6, ry, 0.1), (rx + 0.6, ry, 1.2), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (rx - 0.6, ry, 1.1), (rx + 0.6, ry, 1.1), 0.03, steps=4)
    for j in range(5):
        jx = rx - 0.4 + j * 0.2
        add_cylinder_between_points(verts, faces, face_mats, 0, (jx - 0.2, ry, 0.2), (jx + 0.3, ry - 0.2, 1.6), 0.015, steps=3)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)     # 0
    obj.data.materials.append(material_concrete)  # 1
    obj.data.materials.append(material_tartan)    # 2
    obj.data.materials.append(material_lines)     # 3
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_park_kiosks(name, material_metal, material_concrete, material_light, material_neon):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    original_kiosks = [(-120.0, 100.0, math.radians(-45)), (120.0, 100.0, math.radians(45)),
                       (-120.0, -100.0, math.radians(-135)), (120.0, -100.0, math.radians(135))]
                       
    for kx_org, ky_org, krz in original_kiosks:
        kx = kx_org * cos_t - ky_org * sin_t + dx
        ky = kx_org * sin_t + ky_org * cos_t + dy
        krz_s = krz + theta
        kz = get_terrain_height(kx, ky)
        add_box(kx, ky, kz + 0.25, 1.2, 1.2, 0.5, 1, rz=krz_s)
        add_box(kx, ky, kz + 0.9, 0.2, 0.6, 0.8, 0, rz=krz_s)
        add_box(kx, ky, kz + 1.8, 0.05, 1.4, 1.0, 4, rz=krz_s)
        add_box(kx, ky - 0.04, kz + 1.8, 0.01, 1.2, 0.8, 3, rz=krz_s)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)    # 0
    obj.data.materials.append(material_concrete) # 1
    obj.data.materials.append(material_light)    # 2
    obj.data.materials.append(material_light)    # 3
    obj.data.materials.append(material_neon)     # 4
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_solar_benches(name, material_concrete, material_metal, material_wood, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    original_benches = [(-80.0, 150.0, 0.0), (80.0, 150.0, 0.0), (-100.0, 60.0, math.pi/2), (100.0, 60.0, -math.pi/2),
                        (-100.0, -60.0, math.pi/2), (100.0, -60.0, -math.pi/2)]
               
    for bx_org, by_org, brz in original_benches:
        bx = bx_org * cos_t - by_org * sin_t + dx
        by = bx_org * sin_t + by_org * cos_t + dy
        brz_s = brz + theta
        bz = get_terrain_height(bx, by)
        add_box(bx - 0.9, by, bz + 0.25, 0.3, 0.8, 0.5, 0, rz=brz_s)
        add_box(bx + 0.9, by, bz + 0.25, 0.3, 0.8, 0.5, 0, rz=brz_s)
        add_box(bx, by, bz + 0.4, 1.8, 0.7, 0.08, 2, rz=brz_s)
        add_box(bx, by, bz + 0.45, 1.4, 0.4, 0.02, 1, rz=brz_s)
        add_box(bx + 0.75, by - 0.36, bz + 0.44, 0.05, 0.05, 0.05, 3, rz=brz_s)
        
    # Phase 6: 6 new smart solar benches (4 around Flagship Store, 2 at SW Scenic Overlook)
    new_smart_benches = [
        (165.0, 12.0, math.pi),
        (165.0, -12.0, 0.0),
        (195.0, 12.0, math.pi),
        (195.0, -12.0, 0.0),
        (-136.0, -140.0, math.pi/2),
        (-144.0, -140.0, -math.pi/2)
    ]
    
    for bx, by, brz_s in new_smart_benches:
        bz = get_terrain_height(bx, by)
        cos_b, sin_b = math.cos(brz_s), math.sin(brz_s)
        leg1_x = -0.9 * cos_b
        leg1_y = -0.9 * sin_b
        leg2_x = 0.9 * cos_b
        leg2_y = 0.9 * sin_b
        
        # Concrete supports
        add_box(bx + leg1_x, by + leg1_y, bz + 0.25, 0.3, 0.8, 0.5, 0, rz=brz_s)
        add_box(bx + leg2_x, by + leg2_y, bz + 0.25, 0.3, 0.8, 0.5, 0, rz=brz_s)
        # Wood seat
        add_box(bx, by, bz + 0.4, 1.8, 0.7, 0.08, 2, rz=brz_s)
        # Solar panel insert (metal)
        add_box(bx, by, bz + 0.45, 1.4, 0.4, 0.02, 1, rz=brz_s)
        # Emissive indicator (light)
        add_box(bx + 0.75 * cos_b - 0.36 * -sin_b, by + 0.75 * sin_b - 0.36 * cos_b, bz + 0.44, 0.05, 0.05, 0.05, 3, rz=brz_s)
        
    # Phase 10: Plaza Micro Wind Turbines
    turbine_positions = [
        (110.0, 140.0),   # North-East plaza lawns
        (120.0, -110.0)   # South-East plaza lawns
    ]
    for tx, ty in turbine_positions:
        tz = get_terrain_height(tx, ty)
        # Concrete base foundation (index 0)
        add_box(tx, ty, tz + 0.2, 1.2, 1.2, 0.4, 0)
        # Steel pylon pole (index 1)
        add_box(tx, ty, tz + 3.7, 0.18, 0.18, 7.0, 1)
        # Generator nacelle (index 1)
        add_box(tx, ty, tz + 7.4, 0.4, 0.9, 0.4, 1)
        # Nose cone (index 3 - light for glowing tip)
        add_box(tx, ty - 0.5, tz + 7.4, 0.2, 0.2, 0.2, 3)
        # 3 Aerodynamic blades (index 1 - metal)
        # Blade 1 (Vertical Up)
        add_box(tx, ty - 0.52, tz + 8.3, 0.12, 0.03, 1.8, 1)
        # Blade 2 (Down-Left)
        add_box(tx + 0.78, ty - 0.52, tz + 6.95, 0.12, 0.03, 0.9, 1, rz=math.radians(30))
        # Blade 3 (Down-Right)
        add_box(tx - 0.78, ty - 0.52, tz + 6.95, 0.12, 0.03, 0.9, 1, rz=math.radians(-30))

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete) # 0
    obj.data.materials.append(material_metal)    # 1
    obj.data.materials.append(material_wood)     # 2
    obj.data.materials.append(material_light)    # 3
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_pathway_lighting(name, material_metal, material_light, material_blue, material_orange, material_navy):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    light_positions = [
        (-150.0, 100.0, math.radians(-45)), (150.0, 100.0, math.radians(45)),
        (-150.0, -100.0, math.radians(-135)), (150.0, -100.0, math.radians(135)),
        (-220.0, 0.0, 0.0), (220.0, 0.0, math.pi),
        (0.0, 240.0, math.pi/2), (0.0, -240.0, -math.pi/2),
        (-80.0, 200.0, math.radians(-60)), (80.0, 200.0, math.radians(60)),
        (-80.0, -200.0, math.radians(-120)), (80.0, -200.0, math.radians(120))
    ]
    
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    for idx, (lx, ly, lrz) in enumerate(light_positions):
        # Rotate and translate coordinate
        rx = lx * cos_t - ly * sin_t + dx
        ry = lx * sin_t + ly * cos_t + dy
        # Rotate orientation angle
        rrz = lrz + theta
        
        rz = get_terrain_height(rx, ry)
        add_cylinder_between_points(verts, faces, face_mats, 0, (rx, ry, rz), (rx, ry, rz + 4.5), 0.06, steps=4)
        hx = rx + 0.6 * math.cos(rrz)
        hy = ry + 0.6 * math.sin(rrz)
        add_cylinder_between_points(verts, faces, face_mats, 0, (rx, ry, rz + 4.5), (hx, hy, rz + 4.5), 0.06, steps=4)
        add_box(hx, hy, rz + 4.42, 0.4, 0.1, 0.05, 1, rz=rrz)
        
        # Lamppost Sponsorship Banners
        arm_x = rx + 0.3 * math.cos(rrz + math.pi)
        arm_y = ry + 0.3 * math.sin(rrz + math.pi)
        add_box(arm_x, arm_y, rz + 3.8, 0.6, 0.05, 0.05, 0, rz=rrz + math.pi)
        
        bx = rx + 0.45 * math.cos(rrz + math.pi)
        by = ry + 0.45 * math.sin(rrz + math.pi)
        banner_mat_idx = 2 + (idx % 3)
        add_box(bx, by, rz + 3.05, 0.3, 0.02, 1.5, banner_mat_idx, rz=rrz + math.pi)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal) # 0
    obj.data.materials.append(material_light) # 1
    obj.data.materials.append(material_blue)  # 2
    obj.data.materials.append(material_orange) # 3
    obj.data.materials.append(material_navy)   # 4
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_lab_drone(name, material_metal, material_glass, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    dx = -22.0
    dy = 200.0
    dz = 0.5
    
    add_box(dx, dy, dz + 0.02, 3.0, 3.0, 0.04, 0)
    add_box(dx, dy, dz + 0.05, 2.0, 0.2, 0.02, 2)
    add_box(dx, dy, dz + 0.05, 0.2, 2.0, 0.02, 2)
    add_box(dx, dy, dz + 0.6, 0.8, 0.8, 0.3, 0)
    add_box(dx, dy, dz + 0.8, 0.4, 0.4, 0.15, 1)
    
    for ax, ay in [(-0.5, -0.5), (0.5, -0.5), (-0.5, 0.5), (0.5, 0.5)]:
        add_cylinder_between_points(verts, faces, face_mats, 0, (dx, dy, dz + 0.6), (dx + ax * 1.5, dy + ay * 1.5, dz + 0.8), 0.04, steps=4)
        add_box(dx + ax * 1.5, dy + ay * 1.5, dz + 0.82, 0.8, 0.08, 0.02, 0)
        
    add_box(dx, dy, dz + 0.35, 0.4, 0.4, 0.25, 2)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal) # 0
    obj.data.materials.append(material_glass) # 1
    obj.data.materials.append(material_light) # 2
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_shop_sign(name, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx = -25.5
    cy = 0.0
    cz = 6.8
    
    add_box(cx, cy - 2.4, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy - 2.2, cz + 0.5, 0.2, 0.4, 0.2, 1)
    add_box(cx, cy - 1.6, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy - 1.2, cz - 0.5, 0.2, 0.4, 0.2, 1)
    add_box(cx, cy - 0.8, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy - 0.2, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy + 0.1, cz + 0.1, 0.2, 0.2, 0.8, 1)
    add_box(cx, cy + 0.4, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy + 1.0, cz, 0.2, 0.4, 1.2, 1)
    add_box(cx, cy + 1.3, cz - 0.5, 0.2, 0.4, 0.2, 1)
    add_box(cx, cy + 1.3, cz + 0.5, 0.2, 0.4, 0.2, 1)
    add_box(cx, cy + 2.0, cz - 0.3, 0.2, 0.4, 0.6, 1)
    add_box(cx, cy + 1.8, cz + 0.4, 0.2, 0.3, 0.6, 1)
    add_box(cx, cy + 2.2, cz + 0.4, 0.2, 0.3, 0.6, 1)
    add_box(cx + 0.2, cy, cz - 0.7, 0.6, 6.0, 0.1, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal) # 0
    obj.data.materials.append(material_light) # 1
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_river_pier(name, material_wood, material_metal, material_concrete, material_water):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    t_val = 0.18
    b0 = (1 - t_val)**4
    b1 = 4 * (1 - t_val)**3 * t_val
    b2 = 6 * (1 - t_val)**2 * t_val**2
    b3 = 4 * (1 - t_val) * t_val**3
    b4 = t_val**4
    px = b0 * (-120.0) + b1 * (-125.0) + b2 * (-125.0) + b3 * (-125.0) + b4 * (-120.0)
    py = b0 * 300.0 + b1 * 150.0 + b2 * 0.0 + b3 * (-150.0) + b4 * (-300.0)
    pz = b0 * 3.0 + b1 * 1.25 + b2 * (-0.5) + b3 * (-2.25) + b4 * (-4.0)
    
    add_box(px, py, pz, 6.0, 3.0, 0.12, 0)
    for pillars_x in [px - 2.5, px + 2.5]:
        add_cylinder_between_points(verts, faces, face_mats, 2, (pillars_x, py - 1.0, pz), (pillars_x, py - 1.0, -3.0), 0.25, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 2, (pillars_x, py + 1.0, pz), (pillars_x, py + 1.0, -3.0), 0.25, steps=4)
        
    add_box(px, py - 1.45, pz + 0.6, 6.0, 0.08, 0.9, 1)
    
    for kx in [px - 1.5, px + 1.5]:
        ky = py + 1.2
        kz = -0.5
        add_box(kx, ky, kz, 0.6, 2.4, 0.25, 0)
        add_box(kx, ky, kz + 0.1, 0.45, 1.0, 0.08, 1)
        add_cylinder_between_points(verts, faces, face_mats, 1, (kx - 0.4, ky, kz + 0.16), (kx + 0.4, ky, kz + 0.16), 0.02, steps=3)
        add_box(kx - 0.4, ky, kz + 0.16, 0.04, 0.25, 0.08, 1)
        add_box(kx + 0.4, ky, kz + 0.16, 0.04, 0.25, 0.08, 1)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_wood)     # 0
    obj.data.materials.append(material_metal)    # 1
    obj.data.materials.append(material_concrete) # 2
    obj.data.materials.append(material_water)    # 3
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_classical_and_animal_statues(name, mat_concrete, mat_marble, mat_bronze, mat_gold):
    verts = []
    faces = []
    face_mats = []
    
    mat_neon = bpy.data.materials.get("Stadium_Neon_Cyan")
    
    statue_configs = [
        ("Discobolus", 0.5 * math.pi, 97.0, 1),
        ("Sprinter", 1.5 * math.pi, 97.0, 1),
        ("Wrestlers", 0.0, 120.0, 1),
        ("Cheetah", math.pi, 120.0, 2),
        ("EagleCol", 1.75 * math.pi, 95.0, 2)
    ]
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)

    for s_name, ang, rad, s_mat_idx in statue_configs:
        osx, osy = get_stadium_point(ang, rad, rad + 43.0)
        sx = osx * cos_t - osy * sin_t + dx
        sy = osx * sin_t + osy * cos_t + dy
        ang_shifted = ang + theta
        sz = get_terrain_height(sx, sy)
        ph = 1.2
        pr = 1.1
        
        # 1. Neoclassical Fluted Pedestal - now made of elegant white marble (index 1)
        # Base slab
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, sy, sz), (sx, sy, sz + 0.2), pr, steps=8)
        # Fluted main shaft
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, sy, sz + 0.2), (sx, sy, sz + ph - 0.2), pr * 0.8, steps=16)
        for f in range(8):
            fang = f * 2 * math.pi / 8
            fx = sx + pr * 0.72 * math.cos(fang)
            fy = sy + pr * 0.72 * math.sin(fang)
            add_cylinder_between_points(verts, faces, face_mats, 1, (fx, fy, sz + 0.2), (fx, fy, sz + ph - 0.2), 0.06, steps=4)
        # Neon glowing ring around pedestal
        add_cylinder_between_points(verts, faces, face_mats, 4, (sx, sy, sz + ph - 0.3), (sx, sy, sz + ph - 0.22), pr * 0.84, steps=12)
        # Cap slab
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, sy, sz + ph - 0.2), (sx, sy, sz + ph), pr * 0.95, steps=8)
        
        # 2. Statue Signboard: Marble base (index 1) + angled bronze plaque (index 2)
        # Placed in front of the pedestal facing outward towards the park paths
        sp_x = sx + (pr + 0.35) * math.cos(ang_shifted)
        sp_y = sy + (pr + 0.35) * math.sin(ang_shifted)
        # Signboard base
        add_box_local(sp_x, sp_y, sz + 0.2, 0.45, 0.25, 0.4, 1, rz=ang_shifted)
        # Angled bronze plaque
        add_box_local(sp_x - 0.02 * math.cos(ang_shifted), sp_y - 0.02 * math.sin(ang_shifted), sz + 0.42, 0.38, 0.02, 0.18, 2, rx=math.radians(-30), rz=ang_shifted)
        
        # Ground spotlights (small canisters) pointing towards the statue
        for spot_offset in [-math.pi/4, math.pi/4]:
            spot_ang = ang_shifted + spot_offset
            sp_x = sx + 1.25 * math.cos(spot_ang)
            sp_y = sy + 1.25 * math.sin(spot_ang)
            add_cylinder_between_points(verts, faces, face_mats, 2, 
                                        (sp_x, sp_y, sz + 0.02), 
                                        (sp_x - 0.15 * math.cos(spot_ang), sp_y - 0.15 * math.sin(spot_ang), sz + 0.18), 
                                        0.08, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 4, 
                                        (sp_x - 0.15 * math.cos(spot_ang), sp_y - 0.15 * math.sin(spot_ang), sz + 0.18), 
                                        (sp_x - 0.16 * math.cos(spot_ang), sp_y - 0.16 * math.sin(spot_ang), sz + 0.19), 
                                        0.07, steps=4)
        
        statue_base_z = sz + ph
        
        if s_name == "Discobolus":
            # Right foot/calf anchored on marble base center
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx, sy, statue_base_z), (sx, sy + 0.15, statue_base_z + 0.48), 0.14, steps=6)
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.15, statue_base_z + 0.48), (0.09, 0.09, 0.09)) # knee
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.15, statue_base_z + 0.48), (sx, sy + 0.08, statue_base_z + 0.95), 0.12, steps=6) # thigh
            
            # Left foot (heel raised)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.22, sy - 0.18, statue_base_z + 0.06), (sx - 0.14, sy - 0.1, statue_base_z + 0.35), 0.1, steps=6) # calf
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.14, sy - 0.1, statue_base_z + 0.35), (0.08, 0.08, 0.08)) # knee
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.14, sy - 0.1, statue_base_z + 0.35), (sx - 0.08, sy + 0.08, statue_base_z + 0.85), 0.12, steps=6) # thigh
            
            # Torso bent forward/twisted
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.02, statue_base_z + 0.95), (0.22, 0.18, 0.15))
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.05, statue_base_z + 1.22), (0.24, 0.2, 0.18))
            
            # Head looking down
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.12, statue_base_z + 1.48), (0.13, 0.11, 0.14))
            
            # Left arm (extended down towards right knee)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.2, sy + 0.05, statue_base_z + 1.25), (sx - 0.1, sy + 0.14, statue_base_z + 0.65), 0.09, steps=5)
            # Right arm (swung back carrying discus)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.2, sy + 0.05, statue_base_z + 1.25), (sx + 0.82, sy - 0.5, statue_base_z + 1.58), 0.09, steps=5)
            # Discus (Gold, index 3)
            add_sphere_ellipsoid(verts, faces, face_mats, 3, (sx + 0.82, sy - 0.5, statue_base_z + 1.58), (0.25, 0.25, 0.04))
            
        elif s_name == "Sprinter":
            # Round marble base decorative gold trim
            add_box_local(sx, sy, statue_base_z + 0.02, 1.6, 0.8, 0.04, 3)
            
            # Starting blocks (marble, index 1)
            add_box_local(sx - 0.12, sy - 0.35, statue_base_z + 0.04, 0.14, 0.25, 0.08, 1)
            add_box_local(sx + 0.12, sy - 0.15, statue_base_z + 0.04, 0.14, 0.25, 0.08, 1)
            
            # Torso (angled low in set position)
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.08, statue_base_z + 0.55), (0.22, 0.35, 0.18))
            # Head (tucked down looking at lane)
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.35, statue_base_z + 0.62), (0.13, 0.14, 0.11))
            # Hair/helmet details
            for h in range(4):
                hx = sx - 0.06 + h * 0.04
                hy = sy + 0.34
                hz = statue_base_z + 0.72
                add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (hx, hy, hz), (0.04, 0.04, 0.04))

            # Left Leg (bent forward)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.14, sy - 0.3, statue_base_z + 0.55), (sx - 0.2, sy + 0.05, statue_base_z + 0.38), 0.12, steps=6) # thigh
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.2, sy + 0.05, statue_base_z + 0.38), (0.07, 0.07, 0.07)) # knee
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.2, sy + 0.05, statue_base_z + 0.38), (sx - 0.12, sy - 0.22, statue_base_z + 0.18), 0.1, steps=6) # calf
            # Foot planted on left starting block
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.12, sy - 0.24, statue_base_z + 0.14), (0.06, 0.14, 0.06))
            
            # Right Leg (extended back)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.14, sy - 0.3, statue_base_z + 0.55), (sx + 0.18, sy - 0.6, statue_base_z + 0.3), 0.12, steps=6) # thigh
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx + 0.18, sy - 0.6, statue_base_z + 0.3), (0.07, 0.07, 0.07)) # knee
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.18, sy - 0.6, statue_base_z + 0.3), (sx + 0.12, sy - 0.8, statue_base_z + 0.12), 0.1, steps=6) # calf
            # Foot planted on right starting block
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx + 0.12, sy - 0.82, statue_base_z + 0.08), (0.06, 0.14, 0.06))

            # Left Arm (planted down on fingers)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.26, sy + 0.22, statue_base_z + 0.44), (sx - 0.25, sy + 0.25, statue_base_z + 0.12), 0.08, steps=5) # arm
            # Fingers arching down
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.25, sy + 0.25, statue_base_z + 0.06), (0.06, 0.06, 0.05))
            for f in range(3):
                add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.25, sy + 0.25, statue_base_z + 0.06), (sx - 0.29 + f*0.04, sy + 0.29, statue_base_z), 0.015, steps=3)
            
            # Right Arm (planted down on fingers)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.26, sy + 0.22, statue_base_z + 0.44), (sx + 0.25, sy + 0.25, statue_base_z + 0.12), 0.08, steps=5) # arm
            # Fingers arching down
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx + 0.25, sy + 0.25, statue_base_z + 0.06), (0.06, 0.06, 0.05))
            for f in range(3):
                add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.25, sy + 0.25, statue_base_z + 0.06), (sx + 0.21 + f*0.04, sy + 0.29, statue_base_z), 0.015, steps=3)

        elif s_name == "Wrestlers":
            # Round marble base decorative gold trim
            add_cylinder_between_points(verts, faces, face_mats, 3, (sx, sy, statue_base_z), (sx, sy, statue_base_z + 0.06), pr * 0.98, steps=12)
            
            # Figure A (Lower attacker)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.35, sy, statue_base_z + 0.05), (sx - 0.15, sy + 0.12, statue_base_z + 0.4), 0.13, steps=6) # left leg
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.12, sy - 0.22, statue_base_z + 0.05), (sx - 0.05, sy - 0.05, statue_base_z + 0.4), 0.13, steps=6) # right leg
            # Torso bent double
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.1, sy + 0.02, statue_base_z + 0.46), (0.24, 0.22, 0.32))
            # Arms wrapping Figure B's waist
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.1, sy + 0.02, statue_base_z + 0.46), (sx + 0.25, sy + 0.05, statue_base_z + 0.58), 0.08, steps=4)
            # Head tucked under B's arm
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx + 0.05, sy + 0.12, statue_base_z + 0.42), (0.13, 0.13, 0.13))
            
            # Figure B (Defending standing wrestler)
            # Legs braced wide
            add_cylinder_between_points(verts, faces, face_mats, 2, (sx - 0.42, sy + 0.15, statue_base_z + 0.05), (sx - 0.24, sy + 0.1, statue_base_z + 0.65), 0.14, steps=6) # left leg
            add_cylinder_between_points(verts, faces, face_mats, 2, (sx + 0.45, sy - 0.12, statue_base_z + 0.05), (sx + 0.25, sy - 0.05, statue_base_z + 0.65), 0.14, steps=6) # right leg
            # Braced hips & upright back
            add_sphere_ellipsoid(verts, faces, face_mats, 2, (sx, sy + 0.05, statue_base_z + 0.68), (0.26, 0.24, 0.22))
            add_sphere_ellipsoid(verts, faces, face_mats, 2, (sx + 0.05, sy + 0.08, statue_base_z + 1.05), (0.26, 0.22, 0.35))
            # Head looking down struggling
            add_sphere_ellipsoid(verts, faces, face_mats, 2, (sx + 0.02, sy + 0.18, statue_base_z + 1.34), (0.14, 0.13, 0.14))
            # Left arm locked around B's neck
            add_cylinder_between_points(verts, faces, face_mats, 2, (sx + 0.05, sy + 0.08, statue_base_z + 1.05), (sx - 0.15, sy - 0.05, statue_base_z + 0.88), 0.08, steps=4)
            # Right arm pushed against B's shoulder
            add_cylinder_between_points(verts, faces, face_mats, 2, (sx + 0.05, sy + 0.08, statue_base_z + 1.05), (sx + 0.32, sy + 0.25, statue_base_z + 0.95), 0.08, steps=4)
            
        elif s_name == "Cheetah":
            # Low rock cluster (marble, index 1)
            add_sphere_ellipsoid(verts, faces, face_mats, 1, (sx - 0.35, sy, statue_base_z + 0.15), (0.45, 0.3, 0.22))
            add_sphere_ellipsoid(verts, faces, face_mats, 1, (sx + 0.35, sy, statue_base_z + 0.15), (0.35, 0.35, 0.18))
            
            # Cheetah body (Bronze, index 2)
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy, statue_base_z + 0.42), (0.18, 0.58, 0.24)) # torso
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx, sy + 0.44, statue_base_z + 0.55), (0.13, 0.13, 0.14)) # head
            
            # Beady eyes (gold, index 3)
            add_sphere_ellipsoid(verts, faces, face_mats, 3, (sx - 0.06, sy + 0.52, statue_base_z + 0.58), (0.015, 0.015, 0.015))
            add_sphere_ellipsoid(verts, faces, face_mats, 3, (sx + 0.06, sy + 0.52, statue_base_z + 0.58), (0.015, 0.015, 0.015))
            # Small ears
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx - 0.09, sy + 0.42, statue_base_z + 0.65), (0.03, 0.03, 0.04))
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (sx + 0.09, sy + 0.42, statue_base_z + 0.65), (0.03, 0.03, 0.04))
            
            # Legs: 4 legs extended running
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.1, sy - 0.22, statue_base_z + 0.35), (sx - 0.18, sy - 0.48, statue_base_z + 0.08), 0.06, steps=4) # back left
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.1, sy - 0.22, statue_base_z + 0.35), (sx + 0.18, sy - 0.48, statue_base_z + 0.08), 0.06, steps=4) # back right
            
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx - 0.1, sy + 0.22, statue_base_z + 0.35), (sx - 0.18, sy + 0.48, statue_base_z + 0.08), 0.06, steps=4) # front left
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx + 0.1, sy + 0.22, statue_base_z + 0.35), (sx + 0.18, sy + 0.48, statue_base_z + 0.08), 0.06, steps=4) # front right
            
            # Tail (long thin s-curve)
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (sx, sy - 0.28, statue_base_z + 0.42), (sx, sy - 0.72, statue_base_z + 0.65), 0.03, steps=4)
            
        elif s_name == "EagleCol":
            ex, ey, ez = sx, sy, statue_base_z
            # Rock base
            add_sphere_ellipsoid(verts, faces, face_mats, 1, (ex, ey, ez + 0.12), (0.35, 0.35, 0.22))
            
            # Eagle body
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (ex, ey, ez + 0.38), (0.24, 0.24, 0.32)) # body
            add_sphere_ellipsoid(verts, faces, face_mats, s_mat_idx, (ex, ey + 0.1, ez + 0.72), (0.16, 0.16, 0.16)) # head
            
            # Hooked beak (gold)
            add_cylinder_between_points(verts, faces, face_mats, 3, (ex, ey + 0.1, ez + 0.72), (ex, ey + 0.28, ez + 0.68), 0.045, steps=3)
            # Eyes (gold)
            add_sphere_ellipsoid(verts, faces, face_mats, 3, (ex - 0.08, ey + 0.14, ez + 0.76), (0.015, 0.015, 0.015))
            add_sphere_ellipsoid(verts, faces, face_mats, 3, (ex + 0.08, ey + 0.14, ez + 0.76), (0.015, 0.015, 0.015))
            
            # Outspread wings with 13 individual feather planes
            # Left wing bone structure
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex - 0.15, ey, ez + 0.5), (ex - 0.55, ey - 0.12, ez + 0.8), 0.07, steps=4) # bone 1
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex - 0.55, ey - 0.12, ez + 0.8), (ex - 1.25, ey - 0.25, ez + 1.12), 0.055, steps=4) # bone 2
            for w_step in range(13):
                t = w_step / 12.0
                bx_p = (ex - 0.15) + t * (ex - 1.25 - (ex - 0.15))
                by_p = ey + t * (ey - 0.25 - ey)
                bz_p = (ez + 0.5) + t * (ez + 1.12 - (ez + 0.5))
                tx_p = bx_p - 0.18
                ty_p = by_p - 0.55 - 0.3 * t
                tz_p = bz_p - 0.22 + 0.35 * t
                add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (bx_p, by_p, bz_p), (tx_p, ty_p, tz_p), 0.025, steps=3)
                
            # Right wing bone structure
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex + 0.15, ey, ez + 0.5), (ex + 0.55, ey - 0.12, ez + 0.8), 0.07, steps=4) # bone 1
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex + 0.55, ey - 0.12, ez + 0.8), (ex + 1.25, ey - 0.25, ez + 1.12), 0.055, steps=4) # bone 2
            for w_step in range(13):
                t = w_step / 12.0
                bx_p = (ex + 0.15) + t * (ex + 1.25 - (ex + 0.15))
                by_p = ey + t * (ey - 0.25 - ey)
                bz_p = (ez + 0.5) + t * (ez + 1.12 - (ez + 0.5))
                tx_p = bx_p + 0.18
                ty_p = by_p - 0.55 - 0.3 * t
                tz_p = bz_p - 0.22 + 0.35 * t
                add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (bx_p, by_p, bz_p), (tx_p, ty_p, tz_p), 0.025, steps=3)
                
            # Talons clutching rock
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex - 0.14, ey, ez + 0.2), (ex - 0.16, ey + 0.12, ez + 0.08), 0.05, steps=4) # left leg
            add_cylinder_between_points(verts, faces, face_mats, s_mat_idx, (ex + 0.14, ey, ez + 0.2), (ex + 0.16, ey + 0.12, ez + 0.08), 0.05, steps=4) # right leg
            for toe in range(3):
                ang_t = toe * 0.4 - 0.4
                add_cylinder_between_points(verts, faces, face_mats, 3, (ex - 0.16, ey + 0.12, ez + 0.08), (ex - 0.24 + math.sin(ang_t)*0.08, ey + 0.18 + math.cos(ang_t)*0.08, ez + 0.04), 0.02, steps=4)
                add_cylinder_between_points(verts, faces, face_mats, 3, (ex + 0.16, ey + 0.12, ez + 0.08), (ex + 0.24 + math.sin(ang_t)*0.08, ey + 0.18 + math.cos(ang_t)*0.08, ez + 0.04), 0.02, steps=4)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)  # slot 0
    obj.data.materials.append(mat_marble)    # slot 1
    obj.data.materials.append(mat_bronze)    # slot 2
    obj.data.materials.append(mat_gold)      # slot 3
    obj.data.materials.append(mat_neon)      # slot 4
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_park_fountains(name, mat_concrete, mat_water, mat_metal, mat_neon):
    verts = []
    faces = []
    face_mats = []
    
    fountain_radii = 105.0
    angles = [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]
    
    for ang in angles:
        fx, fy = get_stadium_point(ang, fountain_radii, fountain_radii + 43.0)
        fz = 0.05
        
        steps = 16
        v_bas = len(verts)
        outer_r = 5.0
        inner_r = 4.6
        bh = 0.6
        
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            
            verts.append((fx + outer_r * cos_a, fy + outer_r * sin_a, fz))
            verts.append((fx + outer_r * cos_a, fy + outer_r * sin_a, fz + bh))
            verts.append((fx + inner_r * cos_a, fy + inner_r * sin_a, fz + bh))
            verts.append((fx + inner_r * cos_a, fy + inner_r * sin_a, fz + 0.1))
            
        for j in range(steps):
            next_j = (j + 1) % steps
            o0 = v_bas + 4 * j
            o1 = v_bas + 4 * next_j
            
            faces.append((o0 + 0, o1 + 0, o1 + 1, o0 + 1))
            face_mats.append(0)
            
            faces.append((o0 + 1, o1 + 1, o1 + 2, o0 + 2))
            face_mats.append(0)
            
            faces.append((o0 + 2, o1 + 2, o1 + 3, o0 + 3))
            face_mats.append(0)
            
            faces.append((o0 + 3, o1 + 3, o1 + 0, o0 + 0))
            face_mats.append(0)
            
        v_wat = len(verts)
        for j in range(steps):
            angle = 2 * math.pi * j / steps
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            verts.append((fx + inner_r * cos_a, fy + inner_r * sin_a, fz + bh - 0.15))
            
        v_wat_ctr = len(verts)
        verts.append((fx, fy, fz + bh - 0.15))
        for j in range(steps):
            next_j = (j + 1) % steps
            faces.append((v_wat + j, v_wat + next_j, v_wat_ctr))
            face_mats.append(1)
            
        add_cylinder_between_points(verts, faces, face_mats, 2, (fx, fy, fz + 0.1), (fx, fy, fz + bh + 0.4), 0.5, steps=8)
        add_cylinder_between_points(verts, faces, face_mats, 3, (fx, fy, fz + bh + 0.4), (fx, fy, fz + bh + 3.5), 0.15, steps=6)
        
        jet_offsets = [(1.5, 0.0), (-1.5, 0.0), (0.0, 1.5), (0.0, -1.5)]
        for jx, jy in jet_offsets:
            add_cylinder_between_points(verts, faces, face_mats, 3, (fx + jx, fy + jy, fz + bh - 0.1), (fx + jx, fy + jy, fz + bh + 1.8), 0.06, steps=4)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_water)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_grand_south_gate(name, mat_concrete, mat_glass, mat_metal, mat_wood, mat_light, mat_neon):
    verts = []
    faces = []
    face_mats = []
    
    px, py, pz = 0.0, -142.0, 0.1
    cos_a = -1.0
    sin_a = 0.0
    
    def add_box(lx, ly, lz, sx, sy, sz, mat):
        v_offset = len(verts)
        loc_verts = [
            (-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
            (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)
        ]
        for lv in loc_verts:
            tx = sx + lv[0]
            ty = sy + lv[1]
            tz = sz + lv[2]
            rx = tx * cos_a - ty * sin_a
            ry = tx * sin_a + ty * cos_a
            verts.append((px + rx, py + ry, pz + tz))
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
        for _ in range(6):
            face_mats.append(mat)

    # Pillars
    add_box(2.2, 2.2, 6.5, -8.0, 0.0, 3.25, 0)
    add_box(2.2, 2.2, 6.5, 8.0, 0.0, 3.25, 0)
    
    # Left Pavilion
    add_box(7.0, 3.5, 3.2, -12.5, 0.0, 1.6, 0)
    add_box(5.0, 0.1, 1.4, -12.5, -1.76, 2.0, 1)
    add_box(5.0, 0.4, 0.1, -12.5, -1.8, 1.1, 3)
    
    # Right Pavilion
    add_box(7.0, 3.5, 3.2, 12.5, 0.0, 1.6, 0)
    add_box(5.0, 0.1, 1.4, 12.5, -1.76, 2.0, 1)
    add_box(5.0, 0.4, 0.1, 12.5, -1.8, 1.1, 3)
    
    # Arch Header
    add_box(34.0, 2.6, 0.8, 0.0, 0.0, 6.9, 0)
    add_box(32.0, 2.8, 0.2, 0.0, 0.1, 7.3, 2)
    
    # Signboard
    add_box(16.0, 0.4, 1.8, 0.0, -0.6, 8.2, 2)
    add_box(15.6, 0.1, 1.4, 0.0, -0.81, 8.2, 4)
    
    # Turnstiles
    for idx in range(8):
        tx_local = -6.125 + idx * 1.75
        add_box(0.3, 1.4, 1.1, tx_local, 0.0, 0.55, 2)
        add_box(0.1, 0.1, 1.3, tx_local, 0.0, 0.65, 2)
        add_box(1.2, 0.06, 0.06, tx_local, 0.0, 0.95, 2)
        add_box(0.06, 1.2, 0.06, tx_local, 0.0, 0.8, 2)
        add_box(1.2, 0.06, 0.06, tx_local, 0.0, 0.65, 2)
        
    # Neon Cyan Accent
    add_box(33.0, 0.1, 0.1, 0.0, -1.31, 6.5, 5)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_glass)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_light)
    obj.data.materials.append(mat_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_park_benches_and_amenities(name, mat_concrete, mat_wood, mat_metal, mat_light, mat_paving):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(lx, ly, lz, sx, sy, sz, angle, mat):
        v_offset = len(verts)
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        loc_verts = [
            (-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
            (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)
        ]
        for lv in loc_verts:
            tx = sx + lv[0] * cos_a - lv[1] * sin_a
            ty = sy + lv[0] * sin_a + lv[1] * cos_a
            tz = sz + lv[2]
            verts.append((tx, ty, tz))
        faces.append((v_offset + 0, v_offset + 1, v_offset + 5, v_offset + 4))
        faces.append((v_offset + 1, v_offset + 2, v_offset + 6, v_offset + 5))
        faces.append((v_offset + 2, v_offset + 3, v_offset + 7, v_offset + 6))
        faces.append((v_offset + 3, v_offset + 0, v_offset + 4, v_offset + 7))
        faces.append((v_offset + 0, v_offset + 3, v_offset + 2, v_offset + 1))
        faces.append((v_offset + 4, v_offset + 5, v_offset + 6, v_offset + 7))
        for _ in range(6):
            face_mats.append(mat)

    bench_positions = []
    
    # Cardinal avenues
    bench_positions.append(( 4.2, 132.0, math.pi))
    bench_positions.append((-4.2, 142.0, 0.0))
    bench_positions.append(( 4.2, -132.0, math.pi))
    bench_positions.append((-4.2, -142.0, 0.0))
    bench_positions.append(( 92.0,  4.2, -math.pi/2))
    bench_positions.append((102.0, -4.2,  math.pi/2))
    bench_positions.append((-92.0,  4.2, -math.pi/2))
    bench_positions.append((-102.0, -4.2,  math.pi/2))
    
    # Loops (shifted to avoid avenues and radial paths)
    angles = [math.pi/8, 3*math.pi/8, 5*math.pi/8, 7*math.pi/8, 9*math.pi/8, 11*math.pi/8, 13*math.pi/8, 15*math.pi/8]
    for ang in angles:
        perturb = 3.5 * math.sin(ang * 8.0)
        
        r1 = 84.0 + perturb
        bx1, by1 = get_stadium_point(ang, r1, r1 + 43.0)
        bench_positions.append((bx1, by1, ang + math.pi))
        
        r2 = 117.0 + perturb
        bx2, by2 = get_stadium_point(ang, r2, r2 + 43.0)
        bench_positions.append((bx2, by2, ang + math.pi))

    # Apply path transformation to benches so they stay aligned
    theta = math.radians(12.0)
    dx, dy = 10.0, -15.0
    cos_t, sin_t = math.cos(theta), math.sin(theta)
    
    shifted_positions = []
    for bx, by, bang in bench_positions:
        rx = bx * cos_t - by * sin_t + dx
        ry = bx * sin_t + by * cos_t + dy
        shifted_positions.append((rx, ry, bang + theta))
    bench_positions = shifted_positions

    for bx, by, bang in bench_positions:
        if by >= 43.0:
            r_stad = math.hypot(bx, by - 43.0)
        elif by <= -43.0:
            r_stad = math.hypot(bx, by + 43.0)
        else:
            r_stad = abs(bx)
        angle = math.atan2(by, bx)
        if angle < 0:
            angle += 2 * math.pi
        if abs(angle - 1.75 * math.pi) < 0.25 and r_stad > 98.0 and r_stad < 132.0:
            continue
            
        # Paved pad (bench pocket): 3.6m width x 2.2m depth x 0.05m height
        z_val = get_terrain_height(bx, by)
        add_box(3.6, 2.2, 0.05, bx - 0.5 * math.cos(bang), by - 0.5 * math.sin(bang), z_val + 0.025, bang, 4)
            
        # Bench Model
        add_box(0.12, 0.6, 0.65, bx - 0.85 * math.cos(bang), by - 0.85 * math.sin(bang), z_val + 0.325, bang, 0)
        add_box(0.12, 0.6, 0.65, bx + 0.85 * math.cos(bang), by + 0.85 * math.sin(bang), z_val + 0.325, bang, 0)
        add_box(1.8, 0.12, 0.04, bx - 0.18 * math.sin(bang), by + 0.18 * math.cos(bang), z_val + 0.42, bang, 1)
        add_box(1.8, 0.12, 0.04, bx,                       by,                       z_val + 0.42, bang, 1)
        add_box(1.8, 0.12, 0.04, bx + 0.18 * math.sin(bang), by - 0.18 * math.cos(bang), z_val + 0.42, bang, 1)
        add_box(1.8, 0.04, 0.15, bx + 0.26 * math.sin(bang), by - 0.26 * math.cos(bang), z_val + 0.8, bang, 1)
        add_box(0.04, 0.04, 0.5, bx - 0.6 * math.cos(bang) + 0.24 * math.sin(bang), by - 0.6 * math.sin(bang) - 0.24 * math.cos(bang), z_val + 0.58, bang, 2)
        add_box(0.04, 0.04, 0.5, bx + 0.6 * math.cos(bang) + 0.24 * math.sin(bang), by + 0.6 * math.sin(bang) - 0.24 * math.cos(bang), z_val + 0.58, bang, 2)

        # Smart Solar Panel Overlay on top of backrest (index 2: metal / solar panel)
        add_box(1.4, 0.05, 0.015, bx + 0.26 * math.sin(bang), by - 0.26 * math.cos(bang), z_val + 0.88, bang, 2)
        # Glowing green/cyan outline active indicator (index 3: emissive light)
        add_box(1.36, 0.04, 0.005, bx + 0.26 * math.sin(bang), by - 0.26 * math.cos(bang), z_val + 0.89, bang, 3)
        
        # Glowing USB Ports on bench side supports (metal bezel + glowing light)
        for offset in [-0.85, 0.85]:
            px = bx + offset * math.cos(bang) - 0.28 * math.sin(bang)
            py = by + offset * math.sin(bang) + 0.28 * math.cos(bang)
            # Metal bezel
            add_box(0.08, 0.04, 0.06, px, py, z_val + 0.42, bang, 2)
            # Glowing port (index 3: emissive light)
            px_port = px - 0.02 * math.sin(bang)
            py_port = py + 0.02 * math.cos(bang)
            add_box(0.04, 0.01, 0.02, px_port, py_port, z_val + 0.42, bang, 3)

        # Trash Bin
        tx = bx + 1.8 * math.sin(bang)
        ty = by - 1.8 * math.cos(bang)
        add_box(0.5, 0.5, 0.8, tx, ty, z_val + 0.4, bang, 2)
        add_box(0.42, 0.42, 0.76, tx, ty, z_val + 0.42, bang, 0)

        # Lamppost
        lx = bx - 0.8 * math.cos(bang)
        ly = by - 0.8 * math.sin(bang)
        add_box(0.12, 0.12, 4.0, lx, ly, z_val + 2.0, bang, 2)
        add_box(0.12, 0.8, 0.08, lx + 0.34 * math.cos(bang), ly + 0.34 * math.sin(bang), z_val + 4.0, bang, 2)
        add_box(0.08, 0.4, 0.02, lx + 0.34 * math.cos(bang), ly + 0.34 * math.sin(bang), z_val + 3.95, bang, 3)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_light)
    obj.data.materials.append(mat_paving)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_small_ground_plants(name, mat_greenery, mat_flower_white, mat_flower_red, mat_flower_yellow):
    verts = []
    faces = []
    face_mats = []
    
    random.seed(777)
    for i in range(1600):
        angle = random.uniform(0, 2 * math.pi)
        radius = random.uniform(85.0, 160.0)
        
        tx, ty = get_stadium_point(angle, radius, radius + 43.0)
        
        # Path check
        on_path = False
        if is_point_on_path(tx, ty):
            on_path = True
        else:
            for ang_check in range(4):
                ach = ang_check * 2 * math.pi / 4
                if is_point_on_path(tx + 2.0 * math.cos(ach), ty + 2.0 * math.sin(ach)):
                    on_path = True
                    break
        if on_path:
            continue
            
        # Exclude Warm-up Campus region: x in [-255, -120], y in [-85, 85]
        if -255.0 < tx < -120.0 and -85.0 < ty < 85.0:
            continue
            
        # Exclude Laboratory (0, 200) region (radius 45m)
        if math.hypot(tx - 0.0, ty - 200.0) < 45.0:
            continue
            
        # Exclude Shop (180, 0) region (radius 45m)
        if math.hypot(tx - 180.0, ty - 0.0) < 45.0:
            continue
            
        tz = get_terrain_height(tx, ty) + 0.01
        
        # Asian themed quadrant (Clover clusters)
        if angle >= 0.0 and angle < math.pi / 2.0:
            num_leaves = random.randint(3, 4)
            gh = random.uniform(0.04, 0.08)
            for l in range(num_leaves):
                lang = l * 2 * math.pi / num_leaves + random.uniform(-0.2, 0.2)
                cos_l = math.cos(lang)
                sin_l = math.sin(lang)
                v_off = len(verts)
                lx = tx + 0.04 * cos_l
                ly = ty + 0.04 * sin_l
                verts.append((tx, ty, tz))
                verts.append((lx - 0.02 * sin_l, ly + 0.02 * cos_l, tz + gh))
                verts.append((lx + 0.02 * sin_l, ly - 0.02 * cos_l, tz + gh))
                faces.append((v_off + 0, v_off + 1, v_off + 2))
                face_mats.append(0)
                
        # European themed quadrant (Wildflowers)
        elif angle >= math.pi / 2.0 and angle < math.pi:
            fh = random.uniform(0.1, 0.25)
            v_off = len(verts)
            verts.append((tx - 0.01, ty, tz))
            verts.append((tx + 0.01, ty, tz))
            verts.append((tx + 0.01, ty, tz + fh))
            verts.append((tx - 0.01, ty, tz + fh))
            faces.append((v_off + 0, v_off + 1, v_off + 2, v_off + 3))
            face_mats.append(0)
            
            pw = random.uniform(0.04, 0.07)
            v_p = len(verts)
            verts.append((tx - pw, ty, tz + fh))
            verts.append((tx + pw, ty, tz + fh))
            verts.append((tx, ty - pw, tz + fh))
            verts.append((tx, ty + pw, tz + fh))
            faces.append((v_p + 0, v_p + 1, v_p + 3, v_p + 2))
            face_mats.append(random.choice([1, 2, 3]))
            
        # Tropical themed quadrant (Low-lying Ferns)
        elif angle >= math.pi and angle < 3 * math.pi / 2.0:
            num_fronds = random.randint(5, 7)
            for f in range(num_fronds):
                fang = f * 2 * math.pi / num_fronds + random.uniform(-0.1, 0.1)
                cos_f = math.cos(fang)
                sin_f = math.sin(fang)
                flen = random.uniform(0.12, 0.28)
                fheight = random.uniform(0.08, 0.22)
                
                v_off = len(verts)
                verts.append((tx, ty, tz))
                verts.append((tx + flen * 0.5 * cos_f, ty + flen * 0.5 * sin_f, tz + fheight * 0.6))
                verts.append((tx + flen * cos_f, ty + flen * sin_f, tz + fheight))
                verts.append((tx + flen * 0.9 * cos_f, ty + flen * 0.9 * sin_f, tz + fheight - 0.02))
                verts.append((tx + flen * 0.5 * cos_f - 0.02 * sin_f, ty + flen * 0.5 * sin_f + 0.02 * cos_f, tz + fheight * 0.5))
                verts.append((tx + flen * 0.5 * cos_f + 0.02 * sin_f, ty + flen * 0.5 * sin_f - 0.02 * cos_f, tz + fheight * 0.5))
                faces.append((v_off + 0, v_off + 4, v_off + 2, v_off + 5))
                face_mats.append(0)
                
        # Futurist themed quadrant (Moss Cushions & Glowing Micro-Flowers)
        else:
            if random.random() < 0.6:
                mh = random.uniform(0.05, 0.12)
                mw = random.uniform(0.12, 0.24)
                add_sphere_ellipsoid(verts, faces, face_mats, 0, (tx, ty, tz), (mw, mw, mh), rings=2, segments=5)
            else:
                fh = random.uniform(0.08, 0.2)
                add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, tz), (tx, ty, tz + fh), 0.015, steps=3)
                add_sphere_ellipsoid(verts, faces, face_mats, 4, (tx, ty, tz + fh), (0.04, 0.04, 0.04))
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_greenery)
    obj.data.materials.append(mat_flower_white)
    obj.data.materials.append(mat_flower_red)
    obj.data.materials.append(mat_flower_yellow)
    mat_neon = bpy.data.materials.get("Stadium_Neon_Cyan")
    obj.data.materials.append(mat_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def create_realistic_grass_and_details(name, mat_greenery, mat_flower_white, mat_flower_red, mat_flower_yellow):
    verts = []
    faces = []
    face_mats = []
    
    random.seed(888)
    for i in range(2500):
        angle = random.uniform(0, 2 * math.pi)
        radius = random.uniform(85.0, 160.0)
        
        tx, ty = get_stadium_point(angle, radius, radius + 43.0)
        
        # Path check
        on_path = False
        if is_point_on_path(tx, ty):
            on_path = True
        else:
            for ang_check in range(4):
                ach = ang_check * 2 * math.pi / 4
                if is_point_on_path(tx + 2.0 * math.cos(ach), ty + 2.0 * math.sin(ach)):
                    on_path = True
                    break
        if on_path:
            continue
            
        # Exclude Warm-up Campus region: x in [-255, -120], y in [-85, 85]
        if -255.0 < tx < -120.0 and -85.0 < ty < 85.0:
            continue
            
        # Exclude Laboratory (0, 200) region (radius 45m)
        if math.hypot(tx - 0.0, ty - 200.0) < 45.0:
            continue
            
        # Exclude Shop (180, 0) region (radius 45m)
        if math.hypot(tx - 180.0, ty - 0.0) < 45.0:
            continue
            
        tz = get_terrain_height(tx, ty) + 0.01
        
        if random.random() < 0.88:
            gh = random.uniform(0.12, 0.28)
            gw = random.uniform(0.02, 0.035)
            for j in range(3):
                ang_b = j * math.pi / 3.0 + random.uniform(-0.1, 0.1)
                cos_b = math.cos(ang_b)
                sin_b = math.sin(ang_b)
                v_off = len(verts)
                verts.append((tx - gw * cos_b, ty - gw * sin_b, tz))
                verts.append((tx + gw * cos_b, ty + gw * sin_b, tz))
                verts.append((tx, ty, tz + gh))
                faces.append((v_off + 0, v_off + 1, v_off + 2))
                face_mats.append(0)
        else:
            fh = random.uniform(0.2, 0.4)
            choice = random.choice([1, 2, 3])
            v_off = len(verts)
            
            verts.append((tx - 0.01, ty, tz))
            verts.append((tx + 0.01, ty, tz))
            verts.append((tx + 0.01, ty, tz + fh))
            verts.append((tx - 0.01, ty, tz + fh))
            faces.append((v_off + 0, v_off + 1, v_off + 2, v_off + 3))
            face_mats.append(0)
            
            pw = random.uniform(0.06, 0.1)
            v_p = len(verts)
            verts.append((tx - pw, ty, tz + fh))
            verts.append((tx + pw, ty, tz + fh))
            verts.append((tx, ty - pw, tz + fh))
            verts.append((tx, ty + pw, tz + fh))
            faces.append((v_p + 0, v_p + 1, v_p + 3, v_p + 2))
            face_mats.append(choice)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_greenery)
    obj.data.materials.append(mat_flower_white)
    obj.data.materials.append(mat_flower_red)
    obj.data.materials.append(mat_flower_yellow)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def add_procedural_detailing(mat, type_name='paving'):
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    principled = nodes.get("Principled BSDF")
    if not principled:
        return
        
    if type_name == 'paving':
        voronoi = nodes.new(type='ShaderNodeTexVoronoi')
        voronoi.inputs['Scale'].default_value = 25.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.03
        
        links.new(voronoi.outputs['Distance'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 15.0
        
        mix = nodes.new(type='ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.blend_type = 'MIX'
        mix.inputs['Factor'].default_value = 0.18
        
        links.new(noise.outputs['Color'], mix.inputs[7])
        mix.inputs[6].default_value = principled.inputs['Base Color'].default_value
        links.new(mix.outputs[2], principled.inputs['Base Color'])
        
    elif type_name == 'grass':
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 12.0
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (0.08, 0.28, 0.1, 1.0)
        color_ramp.color_ramp.elements[1].color = (0.22, 0.42, 0.18, 1.0)
        
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.05
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])

    elif type_name == 'concrete':
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 80.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.015
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
        noise_large = nodes.new(type='ShaderNodeTexNoise')
        noise_large.inputs['Scale'].default_value = 6.0
        
        mix = nodes.new(type='ShaderNodeMix')
        mix.data_type = 'RGBA'
        mix.blend_type = 'MIX'
        mix.inputs['Factor'].default_value = 0.15
        
        links.new(noise_large.outputs['Color'], mix.inputs[7])
        mix.inputs[6].default_value = principled.inputs['Base Color'].default_value
        links.new(mix.outputs[2], principled.inputs['Base Color'])
        
    elif type_name == 'wood':
        tex_coord = nodes.new(type='ShaderNodeTexCoord')
        mapping = nodes.new(type='ShaderNodeMapping')
        mapping.inputs['Scale'].default_value[0] = 10.0
        mapping.inputs['Scale'].default_value[1] = 1.0
        mapping.inputs['Scale'].default_value[2] = 1.0
        
        links.new(tex_coord.outputs['Object'], mapping.inputs['Vector'])
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 8.0
        noise.inputs['Detail'].default_value = 4.0
        links.new(mapping.outputs['Vector'], noise.inputs['Vector'])
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (0.24, 0.12, 0.05, 1.0)
        color_ramp.color_ramp.elements[1].color = (0.48, 0.28, 0.14, 1.0)
        
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.03
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    elif type_name == 'white_marble':
        tex_coord = nodes.new(type='ShaderNodeTexCoord')
        
        noise_warp = nodes.new(type='ShaderNodeTexNoise')
        noise_warp.inputs['Scale'].default_value = 5.0
        noise_warp.inputs['Detail'].default_value = 8.0
        noise_warp.inputs['Distortion'].default_value = 2.0
        
        mix_vec = nodes.new(type='ShaderNodeMix')
        mix_vec.data_type = 'VECTOR'
        mix_vec.blend_type = 'MIX'
        mix_vec.inputs['Factor'].default_value = 0.4
        
        links.new(tex_coord.outputs['Object'], mix_vec.inputs[4])
        links.new(noise_warp.outputs['Color'], mix_vec.inputs[5])
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 3.0
        noise.inputs['Detail'].default_value = 12.0
        links.new(mix_vec.outputs[1], noise.inputs['Vector'])
        
        color_ramp = nodes.new(type='ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = (0.95, 0.95, 0.95, 1.0)
        color_ramp.color_ramp.elements.new(0.68)
        color_ramp.color_ramp.elements[1].color = (0.55, 0.55, 0.58, 1.0)
        color_ramp.color_ramp.elements.new(0.72)
        color_ramp.color_ramp.elements[2].color = (0.2, 0.2, 0.22, 1.0)
        color_ramp.color_ramp.elements[3].color = (0.95, 0.95, 0.95, 1.0)
        
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], principled.inputs['Base Color'])
        
        principled.inputs['Roughness'].default_value = 0.12
        try:
            principled.inputs['Specular IOR Level'].default_value = 0.5
        except Exception:
            principled.inputs['Specular'].default_value = 0.5
        
    elif type_name == 'gold':
        principled.inputs['Base Color'].default_value = (0.88, 0.65, 0.18, 1.0)
        principled.inputs['Metallic'].default_value = 1.0
        principled.inputs['Roughness'].default_value = 0.18
        
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 150.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.005
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    elif type_name == 'water':
        principled.inputs['Base Color'].default_value = (0.01, 0.16, 0.22, 1.0)
        principled.inputs['Roughness'].default_value = 0.05
        try:
            principled.inputs['Transmission Weight'].default_value = 0.8
        except Exception:
            principled.inputs['Transmission'].default_value = 0.8
            
        noise = nodes.new(type='ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = 40.0
        noise.inputs['Detail'].default_value = 4.0
        
        bump = nodes.new(type='ShaderNodeBump')
        bump.inputs['Distance'].default_value = 0.06
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], principled.inputs['Normal'])
        
    elif type_name == 'neon_cyan':
        try:
            principled.inputs['Emission Color'].default_value = (0.0, 0.85, 0.95, 1.0)
            principled.inputs['Emission Strength'].default_value = 4.0
        except Exception:
            principled.inputs['Emission'].default_value = (0.0, 0.85, 0.95, 1.0)
            principled.inputs['Emission Strength'].default_value = 4.0

def create_finish_line_system(name, material_metal, material_light, y_pos=-42.195):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(lx, ly, lz, sx, sy, sz, mat):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    # Main timing pillars
    add_box(0.2, 0.2, 5.8, -35.5, y_pos, 2.9, 0)
    add_box(0.2, 0.2, 5.8, -49.0, y_pos, 2.9, 0)
    # Upper support beam
    add_box(13.7, 0.15, 0.15, -42.25, y_pos, 5.8, 0)
    # Timing clock display housing
    add_box(1.8, 0.3, 0.6, -42.25, y_pos, 5.2, 0)
    add_box(1.7, 0.02, 0.5, -42.25, y_pos - 0.155, 5.2, 1)
    
    # Timing sensors on pillars
    add_box(0.2, 0.4, 0.2, -35.5, y_pos - 0.2, 5.4, 0)
    add_box(0.2, 0.4, 0.2, -49.0, y_pos - 0.2, 5.4, 0)
    
    # 3D Photo-finish cameras mounted on the columns (pointing at finish line)
    # Left camera
    add_box(0.12, 0.24, 0.12, -35.5, y_pos - 0.12, 4.2, 0) # camera box
    add_box(0.08, 0.08, 0.12, -35.6, y_pos, 4.2, 1) # camera lens pointing down-inward
    add_cylinder_between_points(verts, faces, face_mats, 0, (-35.5, y_pos - 0.12, 4.2), (-35.5, y_pos, 0.05), 0.008, steps=4) # cabling
    
    # Right camera
    add_box(0.12, 0.24, 0.12, -49.0, y_pos - 0.12, 4.2, 0)
    add_box(0.08, 0.08, 0.12, -48.9, y_pos, 4.2, 1)
    add_cylinder_between_points(verts, faces, face_mats, 0, (-49.0, y_pos - 0.12, 4.2), (-49.0, y_pos, 0.05), 0.008, steps=4)
    
    # Ultrasonic wind gauge sensor next to main timing column
    wx, wy, wz = -34.7, y_pos, 0.05
    # Tripod legs
    add_cylinder_between_points(verts, faces, face_mats, 0, (wx, wy, wz), (wx, wy, wz + 1.2), 0.015, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (wx, wy, wz), (wx - 0.15, wy - 0.15, wz), 0.01, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (wx, wy, wz), (wx + 0.15, wy - 0.15, wz), 0.01, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 0, (wx, wy, wz), (wx, wy + 0.2, wz), 0.01, steps=4)
    # Sensor box
    add_box(0.12, 0.12, 0.12, wx, wy, wz + 1.25, 0)
    # Prongs/horns
    add_cylinder_between_points(verts, faces, face_mats, 0, (wx, wy, wz + 1.3), (wx, wy, wz + 1.45), 0.008, steps=4)
    add_box(0.1, 0.02, 0.02, wx, wy, wz + 1.45, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_long_jump_accessories(name, x, y_start, y_end, z, material_metal, material_wood, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(lx, ly, lz, sx, sy, sz, rx, ry, rz, mat):
        v_off = len(verts)
        cx, cy_v, cz = math.cos(rx), math.cos(ry), math.cos(rz)
        sx_s, sy_s, sz_s = math.sin(rx), math.sin(ry), math.sin(rz)
        loc_v = [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                 (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]
        for lv in loc_v:
            x1 = lv[0] * cy_v - lv[2] * sy_s
            z1 = lv[0] * sy_s + lv[2] * cy_v
            y2 = lv[1] * cx - z1 * sx_s
            z2 = lv[1] * sx_s + z1 * cx
            x3 = x1 * cz - y2 * sz_s
            y3 = x1 * sz_s + y2 * cz
            verts.append((sx + x3, sy + y3, sz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    pit_length = 8.0
    y_start_run = y_start + pit_length
    y_end_run = y_end - pit_length

    # Divider / border boards at both ends
    add_box(0.02, 16.0, 0.15, x - 2.3, y_start_run + 8.0, z + 0.1, math.radians(45), 0, 0, 1)
    add_box(0.02, 16.0, 0.15, x - 2.3, y_end_run - 8.0, z + 0.1, math.radians(45), 0, 0, 1)
    
    takeoff_distances = [2.5, 11.0, 13.0]
    colors = [0, 2, 2]
    
    # Takeoff distance indicator boards at both ends
    # North takeoff markers
    for idx, dist in enumerate(takeoff_distances):
        my = y_end_run - dist
        add_box(0.03, 0.03, 0.4, x - 2.4, my, z + 0.2, 0, 0, 0, 0)
        add_box(0.2, 0.02, 0.15, x - 2.4, my - 0.05, z + 0.35, 0, 0, 0, colors[idx])
        
    # South takeoff markers
    for idx, dist in enumerate(takeoff_distances):
        my = y_start_run + dist
        add_box(0.03, 0.03, 0.4, x - 2.4, my, z + 0.2, 0, 0, 0, 0)
        add_box(0.2, 0.02, 0.15, x - 2.4, my + 0.05, z + 0.35, 0, 0, 0, colors[idx])
        
    # Rakes at both ends
    # North rake
    rake_x = x + 2.3
    rake_y = y_end - 0.2
    add_box(0.03, 0.03, 1.8, rake_x, rake_y, z + 0.8, math.radians(-15), 0, 0, 0)
    add_box(0.8, 0.06, 0.04, rake_x, rake_y - 0.44, z + 0.05, math.radians(-15), 0, 0, 1)
    for tooth in range(6):
        add_box(0.015, 0.015, 0.08, rake_x - 0.35 + tooth * 0.14, rake_y - 0.45, z + 0.02, math.radians(-15), 0, 0, 0)
        
    # South rake
    rake_y_s = y_start + 0.2
    add_box(0.03, 0.03, 1.8, rake_x, rake_y_s, z + 0.8, math.radians(15), 0, 0, 0)
    add_box(0.8, 0.06, 0.04, rake_x, rake_y_s + 0.44, z + 0.05, math.radians(15), 0, 0, 1)
    for tooth in range(6):
        add_box(0.015, 0.015, 0.08, rake_x - 0.35 + tooth * 0.14, rake_y_s + 0.45, z + 0.02, math.radians(15), 0, 0, 0)
        
    # Levelers at both ends
    # North leveler
    add_box(0.03, 0.03, 1.6, x + 2.5, y_end - 0.3, z + 0.7, math.radians(-15), 0, 0, 0)
    add_box(0.9, 0.12, 0.02, x + 2.5, y_end - 0.5, z + 0.05, math.radians(-15), 0, 0, 1)
    # South leveler
    add_box(0.03, 0.03, 1.6, x + 2.5, y_start + 0.3, z + 0.7, math.radians(15), 0, 0, 0)
    add_box(0.9, 0.12, 0.02, x + 2.5, y_start + 0.5, z + 0.05, math.radians(15), 0, 0, 1)
    
    # Wind Gauge Anemometers next to runway at both ends
    # North wind gauge
    wg_x, wg_y_n = x - 2.5, y_end_run - 12.0
    add_box(0.02, 0.02, 1.1, wg_x, wg_y_n, z + 0.55, math.radians(10), 0, 0, 0)
    add_box(0.02, 0.02, 1.1, wg_x - 0.15, wg_y_n + 0.15, z + 0.55, math.radians(-10), math.radians(5), 0, 0)
    add_box(0.02, 0.02, 1.1, wg_x + 0.15, wg_y_n + 0.15, z + 0.55, math.radians(-10), math.radians(-5), 0, 0)
    add_box(0.08, 0.08, 0.12, wg_x, wg_y_n + 0.05, z + 1.12, 0, 0, 0, 0)
    add_box(0.02, 0.18, 0.02, wg_x, wg_y_n + 0.05, z + 1.2, 0, 0, math.radians(45), 2)
    # South wind gauge
    wg_y_s = y_start_run + 12.0
    add_box(0.02, 0.02, 1.1, wg_x, wg_y_s, z + 0.55, math.radians(-10), 0, 0, 0)
    add_box(0.02, 0.02, 1.1, wg_x - 0.15, wg_y_s - 0.15, z + 0.55, math.radians(10), math.radians(5), 0, 0)
    add_box(0.02, 0.02, 1.1, wg_x + 0.15, wg_y_s - 0.15, z + 0.55, math.radians(10), math.radians(-5), 0, 0)
    add_box(0.08, 0.08, 0.12, wg_x, wg_y_s - 0.05, z + 1.12, 0, 0, 0, 0)
    add_box(0.02, 0.18, 0.02, wg_x, wg_y_s - 0.05, z + 1.2, 0, 0, math.radians(45), 2)
    
    # Judges' plastic chairs with red/white flags on stands at both ends
    # North end
    add_box(0.4, 0.4, 0.4, x - 2.8, y_end_run - 5.0, z + 0.2, 0, 0, 0, 0)
    add_box(0.02, 0.02, 0.5, x - 2.8, y_end_run - 4.8, z + 0.6, 0, 0, 0, 0)
    add_box(0.01, 0.15, 0.1, x - 2.8, y_end_run - 4.75, z + 0.85, 0, 0, 0, 2)

    add_box(0.3, 0.3, 0.04, x - 2.4, y_end_run - 2.0, z + 0.02, 0, 0, 0, 0)
    add_box(0.04, 0.04, 1.0, x - 2.4, y_end_run - 2.0, z + 0.5, 0, 0, 0, 0)
    add_box(0.8, 0.1, 0.5, x - 2.4, y_end_run - 2.0, z + 1.1, 0, 0, 0, 0)
    add_box(0.76, 0.01, 0.46, x - 2.4, y_end_run - 2.0 - 0.052, z + 1.1, 0, 0, 0, 2)
    
    # South end
    add_box(0.4, 0.4, 0.4, x - 2.8, y_start_run + 5.0, z + 0.2, 0, 0, 0, 0)
    add_box(0.02, 0.02, 0.5, x - 2.8, y_start_run + 4.8, z + 0.6, 0, 0, 0, 0)
    add_box(0.01, 0.15, 0.1, x - 2.8, y_start_run + 4.75, z + 0.85, 0, 0, 0, 2)

    add_box(0.3, 0.3, 0.04, x - 2.4, y_start_run + 2.0, z + 0.02, 0, 0, 0, 0)
    add_box(0.04, 0.04, 1.0, x - 2.4, y_start_run + 2.0, z + 0.5, 0, 0, 0, 0)
    add_box(0.8, 0.1, 0.5, x - 2.4, y_start_run + 2.0, z + 1.1, 0, 0, 0, 0)
    add_box(0.76, 0.01, 0.46, x - 2.4, y_start_run + 2.0 + 0.052, z + 1.1, 0, 0, 0, 2)
    
    # Rolled-up canvas cover next to long jump pit (Phase 3)
    cover_x = x + 1.8
    add_cylinder_between_points(verts, faces, face_mats, 0, (cover_x, y_start_run + 1.0, z + 0.08), (cover_x, y_start_run + 6.0, z + 0.08), 0.16, steps=5)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cover_x, y_start_run + 2.2, z + 0.08), (cover_x, y_start_run + 2.2, z + 0.08), 0.17, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cover_x, y_start_run + 4.8, z + 0.08), (cover_x, y_start_run + 4.8, z + 0.08), 0.17, steps=4)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_javelin_accessories(name, center, material_metal, material_wood, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    cx, cy = center
    z = 0.05
    
    def add_box(lx, ly, lz, sx, sy, sz, rx, ry, rz, mat):
        v_off = len(verts)
        cx_v, cy_v, cz_v = math.cos(rx), math.cos(ry), math.cos(rz)
        sx_s, sy_s, sz_s = math.sin(rx), math.sin(ry), math.sin(rz)
        loc_v = [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                 (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]
        for lv in loc_v:
            x1 = lv[0] * cy_v - lv[2] * sy_s
            z1 = lv[0] * sy_s + lv[2] * cy_v
            y2 = lv[1] * cx_v - z1 * sx_s
            z2 = lv[1] * sx_s + z1 * cx_v
            x3 = x1 * cz_v - y2 * sz_s
            y3 = x1 * sz_s + y2 * cz_v
            verts.append((sx + x3, sy + y3, sz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    # 1. Tartan Javelin runway: 4.0m wide, 35m long (from y=50.195 to y=85.0)
    # material_blue=0, material_metal=1, material_wood=2, mat_white=3, mat_red=4
    add_box(4.0, 34.8, 0.04, cx, 67.6, z - 0.03, 0, 0, 0, 4)
    # White boundary lines
    add_box(0.05, 34.8, 0.005, cx - 2.0, 67.6, z - 0.01, 0, 0, 0, 3)
    add_box(0.05, 34.8, 0.005, cx + 2.0, 67.6, z - 0.01, 0, 0, 0, 3)
        
    add_box(0.1, 0.8, 0.08, cx, cy, z + 0.04, 0, 0, 0, 0)
    add_box(0.06, 0.06, 0.9, cx, cy - 0.35, z + 0.45, math.radians(15), 0, 0, 0)
    add_box(0.06, 0.06, 0.9, cx, cy + 0.35, z + 0.45, math.radians(-15), 0, 0, 0)
    add_box(0.04, 0.72, 0.06, cx, cy, z + 0.8, 0, 0, 0, 1)
    
    # 5 Detailed Javelins on the rack
    for j_i in range(5):
        jx = cx
        jy = cy - 0.3 + j_i * 0.15
        jz = z + 0.45
        add_box(0.02, 0.02, 2.6, jx, jy, jz, math.radians(45), 0, 0, 2)
        add_box(0.025, 0.025, 0.25, jx + 0.07, jy + 0.07, jz + 0.95, math.radians(45), 0, 0, 0)
        add_box(0.022, 0.022, 0.4, jx - 0.07, jy - 0.07, jz - 0.1, math.radians(45), 0, 0, 4)
        
    # Judges' Safety plexiglass shield
    shield_x, shield_y = cx - 2.8, cy + 2.0
    add_box(0.04, 0.04, 2.0, shield_x, shield_y - 0.8, z + 1.0, 0, 0, 0, 1)
    add_box(0.04, 0.04, 2.0, shield_x, shield_y + 0.8, z + 1.0, 0, 0, 0, 1)
    add_box(0.04, 1.6, 0.04, shield_x, shield_y, z + 2.0, 0, 0, 0, 1)
    add_box(0.04, 1.6, 0.04, shield_x, shield_y, z + 0.02, 0, 0, 0, 1)
    add_box(0.01, 1.56, 1.94, shield_x, shield_y, z + 1.0, 0, 0, 0, 2)

    # Runway wind flag/sock
    add_box(0.15, 0.15, 0.03, cx - 1.5, cy + 3.0, z + 0.015, 0, 0, 0, 0)
    add_box(0.018, 0.018, 1.4, cx - 1.5, cy + 3.0, z + 0.7, 0, 0, 0, 0)
    add_box(0.12, 0.35, 0.12, cx - 1.5 + 0.15, cy + 3.0 + 0.15, z + 1.4, 0, 0, math.radians(45), 4)

    # Curved Takeoff Arc stop board
    arc_center_y = 58.195
    r_arc = 8.0
    ang_steps = 12
    for s in range(ang_steps):
        ang1 = math.radians(-105 + (30 / ang_steps) * s)
        ang2 = math.radians(-105 + (30 / ang_steps) * (s + 1))
        ax1, ay1 = cx + r_arc * math.cos(ang1), arc_center_y + r_arc * math.sin(ang1)
        ax2, ay2 = cx + r_arc * math.cos(ang2), arc_center_y + r_arc * math.sin(ang2)
        add_cylinder_between_points(verts, faces, face_mats, 3, (ax1, ay1, z + 0.01), (ax2, ay2, z + 0.01), 0.035, steps=3)
        
    ang_left = math.radians(-104.48)
    ang_right = math.radians(-75.52)
    center_arc_y = 50.195
    
    for dist in [30.0, 40.0, 50.0]:
        fx = cx + dist * math.cos(ang_left)
        fy = center_arc_y + dist * math.sin(ang_left)
        add_box(0.01, 0.01, 0.6, fx, fy, z + 0.3, 0, 0, 0, 0)
        add_box(0.01, 0.18, 0.12, fx, fy + 0.09, z + 0.54, 0, 0, 0, 4)
        
    for dist in [30.0, 40.0, 50.0]:
        fx = cx + dist * math.cos(ang_right)
        fy = center_arc_y + dist * math.sin(ang_right)
        add_box(0.01, 0.01, 0.6, fx, fy, z + 0.3, 0, 0, 0, 0)
        add_box(0.01, 0.18, 0.12, fx, fy + 0.09, z + 0.54, 0, 0, 0, 3)

    javelin_throws = [65.0, 72.0, 80.0]
    throw_angles = [math.radians(-93.0), math.radians(-87.0), math.radians(-91.0)]
    for idx, dist in enumerate(javelin_throws):
        ang_throw = throw_angles[idx]
        tx = cx + dist * math.cos(ang_throw)
        ty = center_arc_y + dist * math.sin(ang_throw)
        add_box(0.015, 0.015, 0.5, tx, ty, z + 0.25, 0, 0, 0, 0)
        add_box(0.01, 0.15, 0.1, tx, ty + 0.075, z + 0.45, 0, 0, 0, 4)
        
    # Phase 7: Infield Scorer's Desk & Seating
    desk_x, desk_y = -14.0, 56.0
    desk_z = z
    
    # 1. Wooden table top (index 1 - wood)
    add_box(1.8, 0.8, 0.05, desk_x, desk_y, desk_z + 0.75, 0, 0, 0, 1)
    # 2. Four metal legs (index 0 - metal)
    for dx in [-0.8, 0.8]:
        for dy in [-0.3, 0.3]:
            add_box(0.05, 0.05, 0.72, desk_x + dx, desk_y + dy, desk_z + 0.36, 0, 0, 0, 0)
            
    # 3. Laptop on desk (index 0 - metal, index 4 - screen light)
    add_box(0.35, 0.25, 0.02, desk_x, desk_y, desk_z + 0.785, 0, 0, 0, 0)
    add_box(0.35, 0.02, 0.22, desk_x, desk_y + 0.1, desk_z + 0.90, 0, 0, 0, 0)
    add_box(0.31, 0.01, 0.18, desk_x, desk_y + 0.09, desk_z + 0.90, 0, 0, 0, 4) # screen glow
    
    # 4. Two folding chairs behind the desk (facing desk / pointing South)
    for chair_x in [desk_x - 0.45, desk_x + 0.45]:
        chair_y = desk_y + 0.6
        # Seat cushion (index 2 - blue seat)
        add_box(0.42, 0.42, 0.04, chair_x, chair_y, desk_z + 0.44, 0, 0, 0, 2)
        # Backrest (index 2 - blue)
        add_box(0.42, 0.04, 0.3, chair_x, chair_y + 0.2, desk_z + 0.75, 0, 0, 0, 2)
        # Metal frame legs (index 0)
        add_box(0.04, 0.04, 0.42, chair_x - 0.18, chair_y - 0.18, desk_z + 0.21, 0, 0, 0, 0)
        add_box(0.04, 0.04, 0.42, chair_x + 0.18, chair_y - 0.18, desk_z + 0.21, 0, 0, 0, 0)
        add_box(0.04, 0.04, 0.86, chair_x - 0.18, chair_y + 0.18, desk_z + 0.43, 0, 0, 0, 0)
        add_box(0.04, 0.04, 0.86, chair_x + 0.18, chair_y + 0.18, desk_z + 0.43, 0, 0, 0, 0)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blue)
    
    mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    if mat_white:
        obj.data.materials.append(mat_white) # index 3
    else:
        obj.data.materials.append(material_metal)
        
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red) # index 4
    else:
        obj.data.materials.append(material_blue)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_shot_put_accessories(name, center, material_metal, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    cx, cy = center
    z = 0.05
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    r_inner, r_outer = 1.0675, 1.0875
    v_start = len(verts)
    verts.append((cx, cy, z + 0.005))
    for s in range(32):
        ang = 2 * math.pi * s / 32
        verts.append((cx + r_inner * math.cos(ang), cy + r_inner * math.sin(ang), z + 0.005))
    for s in range(32):
        ns = (s + 1) % 32
        faces.append((v_start, v_start + 1 + s, v_start + 1 + ns))
        face_mats.append(3)
    
    v_rim = len(verts)
    for s in range(32):
        ang = 2 * math.pi * s / 32
        cos_a, sin_a = math.cos(ang), math.sin(ang)
        verts.append((cx + r_inner * cos_a, cy + r_inner * sin_a, z))
        verts.append((cx + r_outer * cos_a, cy + r_outer * sin_a, z))
        verts.append((cx + r_inner * cos_a, cy + r_inner * sin_a, z + 0.03))
        verts.append((cx + r_outer * cos_a, cy + r_outer * sin_a, z + 0.03))
    for s in range(32):
        ns = (s + 1) % 32
        off = v_rim + s * 4
        noff = v_rim + ns * 4
        faces.append((off + 2, noff + 2, noff + 3, off + 3))
        faces.append((off + 0, off + 2, noff + 2, noff + 0))
        faces.append((off + 1, noff + 1, noff + 3, off + 3))
        for _ in range(3): face_mats.append(1)

    tb_r = 1.0675
    tb_angle_center = math.radians(-90.0)
    tb_span = math.radians(65.0)
    tb_steps = 6
    for s in range(tb_steps):
        ang1 = tb_angle_center - tb_span/2 + (tb_span / tb_steps) * s
        ang2 = tb_angle_center - tb_span/2 + (tb_span / tb_steps) * (s + 1)
        tx1, ty1 = cx + tb_r * math.cos(ang1), cy + tb_r * math.sin(ang1)
        tx2, ty2 = cx + tb_r * math.cos(ang2), cy + tb_r * math.sin(ang2)
        add_cylinder_between_points(verts, faces, face_mats, 2, (tx1, ty1, z + 0.05), (tx2, ty2, z + 0.05), 0.055, steps=3)
        add_box_local((tx1+tx2)/2, (ty1+ty2)/2, z + 0.105, 0.02, 0.02, 0.015, 1)

    for ang_deg in [-107.46, -72.54]:
        ang = math.radians(ang_deg)
        ax1, ay1 = cx + 1.0675 * math.cos(ang), cy + 1.0675 * math.sin(ang)
        ax2, ay2 = cx + 25.0 * math.cos(ang), cy + 25.0 * math.sin(ang)
        add_cylinder_between_points(verts, faces, face_mats, 2, (ax1, ay1, z + 0.005), (ax2, ay2, z + 0.005), 0.025, steps=3)
        
    for dist in [15.0, 20.0, 25.0]:
        ang_m = math.radians(-90.0)
        tx = cx + dist * math.cos(ang_m)
        ty = cy + dist * math.sin(ang_m)
        add_box_local(tx, ty, z + 0.1, 0.3, 0.04, 0.2, 2)
        add_box_local(tx, ty, z + 0.02, 0.04, 0.04, 0.16, 1)

    # Ball rack with shot put balls (offset to West side: cx - 1.5, cy + 0.3)
    add_box_local(cx - 1.5, cy + 0.3, z + 0.02, 0.4, 0.4, 0.04, 0)
    add_box_local(cx - 1.5, cy + 0.3, z + 0.4, 0.05, 0.05, 0.8, 0)
    add_box_local(cx - 1.5, cy + 0.3, z + 0.8, 0.35, 0.35, 0.05, 0)
    add_box_local(cx - 1.67, cy + 0.3, z + 0.83, 0.01, 0.35, 0.06, 0)
    add_box_local(cx - 1.33, cy + 0.3, z + 0.83, 0.01, 0.35, 0.06, 0)
    add_box_local(cx - 1.5, cy + 0.13, z + 0.83, 0.35, 0.01, 0.06, 0)
    add_box_local(cx - 1.5, cy + 0.47, z + 0.83, 0.35, 0.01, 0.06, 0)
    
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx - 1.58, cy + 0.22, z + 0.86), (0.05, 0.05, 0.05), rings=4, segments=6)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx - 1.42, cy + 0.22, z + 0.86), (0.045, 0.045, 0.045), rings=4, segments=6)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx - 1.58, cy + 0.38, z + 0.86), (0.052, 0.052, 0.052), rings=4, segments=6)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx - 1.42, cy + 0.38, z + 0.86), (0.048, 0.048, 0.048), rings=4, segments=6)
    
    # Cleaning push-broom (offset to West-North-West side: cx - 1.8, cy + 0.5)
    add_box_local(cx - 1.8, cy + 0.5, z + 0.7, 0.03, 0.03, 1.4, 0)
    add_box_local(cx - 1.8, cy + 0.5, z + 0.04, 0.4, 0.08, 0.08, 1)

    # Chalk stand with towel (offset to West side: cx - 1.3, cy - 0.2)
    add_box_local(cx - 1.3, cy - 0.2, z + 0.02, 0.3, 0.3, 0.04, 0)
    add_box_local(cx - 1.3, cy - 0.2, z + 0.45, 0.04, 0.04, 0.9, 0)
    add_box_local(cx - 1.3, cy - 0.2, z + 0.9, 0.3, 0.3, 0.1, 0)
    add_box_local(cx - 1.3, cy - 0.2, z + 0.92, 0.26, 0.26, 0.04, 2)
    add_box_local(cx - 1.46, cy - 0.2, z + 0.76, 0.02, 0.15, 0.24, 0)
    
    # Towel rack and wooden bench for athletes (offset to West side: cx - 2.0, cy - 0.5)
    add_box_local(cx - 2.0, cy - 0.5, z + 0.2, 0.3, 1.2, 0.4, 1) # wooden bench structure
    add_box_local(cx - 2.0, cy - 0.5, z + 0.42, 0.26, 1.16, 0.04, 3) # concrete/wood seat plank
    
    # Electronic Distance Measurement (EDM) on tripod (placed West-South-West at cx - 1.5, cy - 1.2)
    edm_x, edm_y = cx - 1.5, cy - 1.2
    add_box_local(edm_x, edm_y, z + 0.55, 0.025, 0.025, 1.1, 3)
    add_box_local(edm_x - 0.12, edm_y - 0.12, z + 0.55, 0.025, 0.025, 1.1, 3)
    add_box_local(edm_x + 0.12, edm_y - 0.12, z + 0.55, 0.025, 0.025, 1.1, 3)
    add_box_local(edm_x, edm_y, z + 1.15, 0.12, 0.12, 0.16, 0)
    add_box_local(edm_x, edm_y + 0.061, z + 1.15, 0.08, 0.002, 0.08, 2)
    
    # Small cones on the landing grass sector (red and white)
    for c_idx, dist in enumerate([21.0, 22.5]):
        c_ang = math.radians(-90.0 + (-3.0 if c_idx == 0 else 3.0))
        tx = cx + dist * math.cos(c_ang)
        ty = cy + dist * math.sin(c_ang)
        add_box_local(tx, ty, z + 0.01, 0.15, 0.15, 0.02, 1) # base
        add_box_local(tx, ty, z + 0.05, 0.1, 0.1, 0.08, 0 if c_idx == 0 else 2) # red/white cone body
        add_box_local(tx, ty, z + 0.12, 0.06, 0.06, 0.08, 0 if c_idx == 0 else 2)
        add_box_local(tx, ty, z + 0.18, 0.03, 0.03, 0.06, 0 if c_idx == 0 else 2)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_blue)  # 0
    obj.data.materials.append(material_metal) # 1
    
    mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    if mat_white:
        obj.data.materials.append(mat_white) # 2
    else:
        obj.data.materials.append(material_metal)
        
    mat_concrete = bpy.data.materials.get("Stadium_Concrete")
    if mat_concrete:
        obj.data.materials.append(mat_concrete) # 3
    else:
        obj.data.materials.append(material_metal)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_starting_blocks(name, start_y, material_metal, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.05
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # 9 lanes starting blocks
    for i in range(9):
        x_lane = - (36.5 + (i + 0.5) * 1.22)
        
        # Central spine (metal rail)
        add_box_local(x_lane, start_y + 0.3, z + 0.01, 0.05, 0.55, 0.015, 0) # metal spine
        
        # Pedals (angled 40 deg, blue)
        add_box_local(x_lane - 0.08, start_y + 0.22, z + 0.04, 0.08, 0.12, 0.02, 1, rx=math.radians(-40))
        add_box_local(x_lane + 0.08, start_y + 0.38, z + 0.04, 0.08, 0.12, 0.02, 1, rx=math.radians(-40))
        
        # Sensor box
        add_box_local(x_lane, start_y + 0.59, z + 0.02, 0.06, 0.06, 0.04, 0)
        
        # Cable from sensor box to grass edge (individual thin lines)
        add_cylinder_between_points(verts, faces, face_mats, 0, 
                                    (x_lane, start_y + 0.62, z + 0.02), 
                                    (x_lane, start_y + 0.85, z + 0.005), 
                                    0.006, steps=4)

    # Main distribution cable running along the grass edge
    x_min_block = - (36.5 + 8.5 * 1.22)
    x_max_block = - 35.6
    add_cylinder_between_points(verts, faces, face_mats, 0, 
                                (x_min_block, start_y + 0.85, z + 0.005), 
                                (x_max_block, start_y + 0.85, z + 0.005), 
                                0.012, steps=4)
    # Cable from edge to junction box
    add_cylinder_between_points(verts, faces, face_mats, 0, 
                                (x_max_block, start_y + 0.85, z + 0.005), 
                                (x_max_block, start_y + 1.2, z + 0.04), 
                                0.012, steps=4)

    # Central trackside junction box
    add_box_local(x_max_block, start_y + 1.2, z + 0.08, 0.18, 0.24, 0.16, 0)
    # Status lights on top of junction box (glowing index 2)
    add_box_local(x_max_block - 0.05, start_y + 1.15, z + 0.165, 0.02, 0.02, 0.01, 2)
    add_box_local(x_max_block + 0.05, start_y + 1.15, z + 0.165, 0.02, 0.02, 0.01, 2)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_blue)
    
    mat_light = bpy.data.materials.get("Stadium_Light")
    if mat_light:
        obj.data.materials.append(mat_light)
    else:
        obj.data.materials.append(material_blue)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_trackside_hurdles(name, material_metal, material_wood):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.05
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # Place hurdles in lanes 8 and 9 (indexes 7 and 8)
    y_vals = [40.0, 31.5, 23.0, 14.5, 6.0, -2.5]
    for y_val in y_vals:
        for lane_idx in [7, 8]:
            x_lane = - (36.5 + (lane_idx + 0.5) * 1.22)
            
            # Hurdle legs
            add_box_local(x_lane - 0.5, y_val, z + 0.01, 0.03, 0.6, 0.02, 0)
            add_box_local(x_lane - 0.5, y_val - 0.25, z + 0.42, 0.02, 0.02, 0.82, 0)
            
            add_box_local(x_lane + 0.5, y_val, z + 0.01, 0.03, 0.6, 0.02, 0)
            add_box_local(x_lane + 0.5, y_val - 0.25, z + 0.42, 0.02, 0.02, 0.82, 0)
            
            # Striped barrier
            seg_w = 1.0 / 5
            for s in range(5):
                seg_x = x_lane - 0.5 + s * seg_w + seg_w / 2
                mat_seg = 2 if s % 2 == 0 else 3
                add_box_local(seg_x, y_val - 0.25, z + 0.82, seg_w, 0.025, 0.07, mat_seg)
                
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    
    mat_white = bpy.data.materials.get("Hurdle_White")
    if not mat_white:
        mat_white = bpy.data.materials.get("Stadium_Chalk_Line")
    obj.data.materials.append(mat_white) # index 2
    
    mat_black = bpy.data.materials.get("Hurdle_Black")
    if not mat_black:
        mat_black = bpy.data.materials.get("Stadium_Metal")
    obj.data.materials.append(mat_black) # index 3
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_led_advertising_boards(name, material_metal, material_light, material_blue=None, material_orange=None, material_red=None):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.05
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    for idx, cy in enumerate([ -38.0 + 4.0 * i for i in range(20) ]):
        if cy > 38.0:
            continue
        # Frame
        add_box_local(-35.8, cy, z + 0.25, 0.12, 3.9, 0.5, 0)
        # Emissive screen
        add_box_local(-35.73, cy, z + 0.25, 0.02, 3.86, 0.46, 1)
        
        # Overlay colorful sponsor ads on the boards:
        # Alternating patterns to simulate multiple advertisements
        if idx % 3 == 0:
            # RUNCYRA sponsor: Blue background with orange/white details
            add_box_local(-35.71, cy - 0.8, z + 0.25, 0.01, 1.2, 0.36, 2) # Blue
            add_box_local(-35.71, cy + 0.8, z + 0.25, 0.01, 1.2, 0.36, 3) # Orange
            # White separator dots/ticks
            add_box_local(-35.70, cy, z + 0.25, 0.01, 0.2, 0.2, 4)
        elif idx % 3 == 1:
            # TOKYO 2026 sponsor: Orange background with blue details
            add_box_local(-35.71, cy - 0.8, z + 0.25, 0.01, 1.2, 0.36, 3) # Orange
            add_box_local(-35.71, cy + 0.8, z + 0.25, 0.01, 1.2, 0.36, 2) # Blue
            add_box_local(-35.70, cy, z + 0.25, 0.01, 0.3, 0.1, 4)
        else:
            # Red/White stripes sponsor
            add_box_local(-35.71, cy - 1.0, z + 0.25, 0.01, 0.8, 0.36, 5) # Red
            add_box_local(-35.71, cy, z + 0.25, 0.01, 0.8, 0.36, 4) # White
            add_box_local(-35.71, cy + 1.0, z + 0.25, 0.01, 0.8, 0.36, 5) # Red
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)   # 0
    obj.data.materials.append(material_light)   # 1
    
    # Optional sponsor detailing materials
    for m in [material_blue, material_orange, material_light, material_red]:
        if m: obj.data.materials.append(m)
        else: obj.data.materials.append(material_light)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_team_dugouts(name, x_pos, y_pos, z_pos, material_metal, material_wood, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    for dy_offset in [-15.0, 15.0]:
        cx, cy, cz = x_pos, y_pos + dy_offset, z_pos
        
        def add_box(lx, ly, lz, sx, sy, sz, mat):
            v_off = len(verts)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                verts.append((cx + sx + dx, cy + sy + dy, cz + sz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box(0.1, 4.0, 0.1, -1.0, 0.0, 0.05, 0)
        add_box(0.1, 0.1, 2.0, -1.0, -2.0, 1.0, 0)
        add_box(0.1, 0.1, 2.0, -1.0, 2.0, 1.0, 0)
        add_box(2.0, 0.1, 0.1, 0.0, -2.0, 2.0, 0)
        add_box(2.0, 0.1, 0.1, 0.0, 2.0, 2.0, 0)
        add_box(0.1, 4.0, 0.1, 1.0, 0.0, 2.0, 0)
        
        add_box(0.5, 3.8, 0.08, -0.4, 0.0, 0.45, 1)
        add_box(0.08, 0.5, 0.45, -0.4, -1.7, 0.225, 0)
        add_box(0.08, 0.5, 0.45, -0.4, 1.7, 0.225, 0)
        
        add_box(2.0, 4.0, 0.04, 0.0, 0.0, 2.02, 2)
        add_box(0.04, 2.0, 2.0, -1.0, 0.0, 1.0, 2)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blue)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_broadcast_drones(name, drone_positions, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    for dp_idx, pos in enumerate(drone_positions):
        dx, dy, dz = pos
        
        add_sphere_ellipsoid(verts, faces, face_mats, 0, (dx, dy, dz), (0.15, 0.15, 0.08), rings=4, segments=6)
        add_cylinder_between_points(verts, faces, face_mats, 0, (dx, dy, dz), (dx, dy, dz - 0.15), 0.04, steps=4)
        add_sphere_ellipsoid(verts, faces, face_mats, 1, (dx, dy, dz - 0.16), (0.02, 0.02, 0.02), rings=2, segments=4)
        
        arm_len = 0.35
        for arm in range(4):
            ang = arm * math.pi / 2 + math.pi/4
            ax = dx + arm_len * math.cos(ang)
            ay = dy + arm_len * math.sin(ang)
            add_cylinder_between_points(verts, faces, face_mats, 0, (dx, dy, dz), (ax, ay, dz + 0.05), 0.012, steps=3)
            add_cylinder_between_points(verts, faces, face_mats, 0, (ax, ay, dz + 0.03), (ax, ay, dz + 0.08), 0.025, steps=3)
            add_cylinder_between_points(verts, faces, face_mats, 0, (ax - 0.15, ay, dz + 0.08), (ax + 0.15, ay, dz + 0.08), 0.005, steps=3)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_media_boxes(name, rx, ry, z, material_metal, material_wood, material_glass, material_light):
    verts = []
    faces = []
    face_mats = []
    
    angles = [math.pi * (0.9 + 0.04 * i) for i in range(6)]
    for ang in angles:
        cx, cy = get_stadium_point(ang, rx, ry)
        cz = z
        
        p1_x, p1_y = get_stadium_point(ang - 0.005, rx, ry)
        p2_x, p2_y = get_stadium_point(ang + 0.005, rx, ry)
        rot_z = math.atan2(p2_y - p1_y, p2_x - p1_x)
        c_r = math.cos(rot_z)
        s_r = math.sin(rot_z)
        
        def add_box(lx, ly, lz, sx, sy, sz, mat):
            v_off = len(verts)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx_v = (sx + dx) * c_r - (sy + dy) * s_r
                ry_v = (sx + dx) * s_r + (sy + dy) * c_r
                verts.append((cx + rx_v, cy + ry_v, cz + sz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box(2.0, 1.8, 0.08, 0.0, 0.0, 0.04, 0)
        add_box(0.08, 0.08, 2.2, -0.96, -0.86, 1.1, 0)
        add_box(0.08, 0.08, 2.2, 0.96, -0.86, 1.1, 0)
        add_box(0.08, 0.08, 2.2, 0.96, 0.86, 1.1, 0)
        add_box(0.08, 0.08, 2.2, -0.96, 0.86, 1.1, 0)
        add_box(2.0, 1.8, 0.08, 0.0, 0.0, 2.16, 0)
        
        add_box(2.0, 0.04, 1.1, 0.0, -0.86, 1.35, 2)
        add_box(0.04, 1.8, 1.1, -0.96, 0.0, 1.35, 2)
        add_box(0.04, 1.8, 1.1, 0.96, 0.0, 1.35, 2)
        
        add_box(1.8, 0.5, 0.04, 0.0, -0.4, 0.8, 1)
        add_box(0.4, 0.3, 0.3, -0.4, -0.4, 0.97, 0)
        add_box(0.38, 0.02, 0.28, -0.4, -0.56, 0.97, 3)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_medical_and_coaching_stations(name, mat_metal, mat_wood, mat_blue, mat_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    def add_tent(tx, ty, tz, tw, td, th, mat_fabric_idx, mat_frame_idx):
        # 4 metal posts
        add_box_local(tx - tw/2, ty - td/2, tz + th/2, 0.05, 0.05, th, mat_frame_idx)
        add_box_local(tx + tw/2, ty - td/2, tz + th/2, 0.05, 0.05, th, mat_frame_idx)
        add_box_local(tx + tw/2, ty + td/2, tz + th/2, 0.05, 0.05, th, mat_frame_idx)
        add_box_local(tx - tw/2, ty + td/2, tz + th/2, 0.05, 0.05, th, mat_frame_idx)
        # Pyramid fabric roof structure
        v_roof = len(verts)
        verts.append((tx - tw/2, ty - td/2, tz + th))
        verts.append((tx + tw/2, ty - td/2, tz + th))
        verts.append((tx + tw/2, ty + td/2, tz + th))
        verts.append((tx - tw/2, ty + td/2, tz + th))
        verts.append((tx, ty, tz + th + 0.8)) # Peak
        
        faces.append((v_roof + 0, v_roof + 1, v_roof + 4))
        faces.append((v_roof + 1, v_roof + 2, v_roof + 4))
        faces.append((v_roof + 2, v_roof + 3, v_roof + 4))
        faces.append((v_roof + 3, v_roof + 0, v_roof + 4))
        for _ in range(4): face_mats.append(mat_fabric_idx)

    # 1. First Aid & Medical Station Canopy (North-East, x = 28.0, y = 15.0)
    # mat_metal=0, mat_wood=1, mat_blue=2, mat_light=3, mat_red=4
    add_tent(28.0, 15.0, 0.05, 3.2, 3.2, 2.2, 3, 0) # glowing white fabric tent
    # Red cross decals on top
    add_box_local(28.0, 15.0, 2.8, 0.8, 0.18, 0.02, 4)
    add_box_local(28.0, 15.0, 2.8, 0.18, 0.8, 0.02, 4)
    # Medical Cot/Stretcher inside tent
    add_box_local(28.0, 15.0, 0.45, 0.8, 1.9, 0.04, 3) # white mattress
    add_box_local(28.0, 15.0, 0.22, 0.82, 1.92, 0.4, 0) # metal frames
    # Medical supply cooler & oxygen tank
    add_box_local(27.0, 16.0, 0.25, 0.4, 0.4, 0.4, 3) # white cooler
    add_box_local(27.0, 16.0, 0.46, 0.06, 0.32, 0.02, 4) # red handles
    add_cylinder_between_points(verts, faces, face_mats, 2, (29.0, 16.0, 0.05), (29.0, 16.0, 0.65), 0.08, steps=5) # oxygen tank

    # 2. Coaching & Athlete Lounge Altán (South-West, x = -28.0, y = -15.0)
    add_tent(-28.0, -15.0, 0.05, 4.0, 4.0, 2.2, 2, 0) # blue fabric tent
    # Wooden coaching table
    add_box_local(-28.0, -15.0, 0.76, 0.8, 1.6, 0.04, 1) # table top
    add_box_local(-28.0, -15.0, 0.38, 0.74, 1.54, 0.72, 0) # metal legs
    # Laptop open on table
    add_box_local(-28.0, -15.0, 0.8, 0.32, 0.24, 0.02, 0) # keyboard base
    add_box_local(-28.0, -15.1, 0.9, 0.32, 0.02, 0.22, 3, rx=math.radians(-30)) # screen (glowing light)
    # 2 coaching chairs
    add_box_local(-28.0, -14.0, 0.45, 0.4, 0.4, 0.82, 0)
    add_box_local(-28.0, -16.0, 0.45, 0.4, 0.4, 0.82, 0)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_metal)
    obj.data.materials.append(mat_wood)
    obj.data.materials.append(mat_blue)
    obj.data.materials.append(mat_light)
    
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red) # index 4
    else:
        obj.data.materials.append(mat_light)
        
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_sector_distance_boards(name, material_metal, material_light, material_red):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rx=0.0, ry=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx), math.sin(rx)
        cos_y, sin_y = math.cos(ry), math.sin(ry)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cz if 'cz' in locals() else x1 * sin_z + y2 * cos_z # fallback safety
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    def add_3d_digit(cx, cy, cz, val_str, angle, mat_idx, scale=0.22):
        cos_a = math.cos(angle)
        sin_a = math.sin(angle)
        seg_w = 0.08 * scale
        seg_t = 0.015 * scale
        segments = {
            '0': [1, 1, 1, 1, 1, 1, 0], '1': [0, 1, 1, 0, 0, 0, 0], '2': [1, 1, 0, 1, 1, 0, 1],
            '3': [1, 1, 1, 1, 0, 0, 1], '4': [0, 1, 1, 0, 0, 1, 1], '5': [1, 0, 1, 1, 0, 1, 1],
            '6': [1, 0, 1, 1, 1, 1, 1], '7': [1, 1, 1, 0, 0, 0, 0], '8': [1, 1, 1, 1, 1, 1, 1],
            '9': [1, 1, 1, 1, 0, 1, 1]
        }
        char_spacing = 0.14 * scale
        start_offset_x = -((len(val_str) - 1) * char_spacing) / 2
        for char_idx, char in enumerate(val_str):
            if char not in segments: continue
            segs = segments[char]
            lx_char = start_offset_x + char_idx * char_spacing
            
            # Local segment coordinates facing board face
            seg_coords = [
                (0.0, 0.0, seg_w*2, seg_w, seg_t*1.5, seg_t),         # a
                (seg_w/2, 0.0, seg_w*1.5, seg_t, seg_t*1.5, seg_w),   # b
                (seg_w/2, 0.0, seg_w*0.5, seg_t, seg_t*1.5, seg_w),   # c
                (0.0, 0.0, 0.0, seg_w, seg_t*1.5, seg_t),             # d
                (-seg_w/2, 0.0, seg_w*0.5, seg_t, seg_t*1.5, seg_w),  # e
                (-seg_w/2, 0.0, seg_w*1.5, seg_t, seg_t*1.5, seg_w),  # f
                (0.0, 0.0, seg_w, seg_w, seg_t*1.5, seg_t)            # g
            ]
            for s_idx, active in enumerate(segs):
                if not active: continue
                sc = seg_coords[s_idx]
                clx = lx_char + sc[0]
                cly = sc[1]
                clz = sc[2]
                rx_val = clx * cos_a - cly * sin_a
                ry_val = clx * sin_a + cly * cos_a
                v_off = len(verts)
                lx, ly, lz = sc[3], sc[4], sc[5]
                for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                    vx = lv[0] * cos_a - lv[1] * sin_a
                    vy = lv[0] * sin_a + lv[1] * cos_a
                    verts.append((cx + rx_val + vx, cy + ry_val + vy, cz + clz + lv[2]))
                faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
                faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
                faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
                faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
                faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
                faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
                for _ in range(6): face_mats.append(mat_idx)

    # 1. Shot Put Distance Boards: 15m, 20m, 25m
    sp_cx, sp_cy = -22.0, 44.0
    sp_left = math.radians(-107.46)
    sp_right = math.radians(-72.54)
    
    for dist in [15, 20, 25]:
        val_str = str(dist)
        # Left edge board
        lx = sp_cx + dist * math.cos(sp_left)
        ly = sp_cy + dist * math.sin(sp_left)
        ang_left = sp_left + math.pi/2
        add_box_local(lx, ly, 0.2, 0.45, 0.08, 0.35, 0, rx=math.radians(-15), rz=ang_left)
        add_box_local(lx, ly - 0.042 * math.cos(ang_left), 0.205, 0.41, 0.005, 0.31, 2, rx=math.radians(-15), rz=ang_left) # Red face
        add_3d_digit(lx, ly - 0.048 * math.cos(ang_left), 0.12, val_str, ang_left, 1, scale=0.14) # Glowing white digit
        add_box_local(lx, ly, 0.385, 0.42, 0.04, 0.02, 1, rx=math.radians(-15), rz=ang_left) # Glowing LED light bar on top
        
        # Right edge board
        rx = sp_cx + dist * math.cos(sp_right)
        ry = sp_cy + dist * math.sin(sp_right)
        ang_right = sp_right + math.pi/2
        add_box_local(rx, ry, 0.2, 0.45, 0.08, 0.35, 0, rx=math.radians(-15), rz=ang_right)
        add_box_local(rx, ry - 0.042 * math.cos(ang_right), 0.205, 0.41, 0.005, 0.31, 2, rx=math.radians(-15), rz=ang_right) # Red face
        add_3d_digit(rx, ry - 0.048 * math.cos(ang_right), 0.12, val_str, ang_right, 1, scale=0.14) # Glowing white digit
        add_box_local(rx, ry, 0.385, 0.42, 0.04, 0.02, 1, rx=math.radians(-15), rz=ang_right) # Glowing LED light bar on top

    # 2. Discus/Hammer Distance Boards: 40m, 50m, 60m, 70m
    d_cx, d_cy = -15.0, -55.0
    d_left = math.radians(57.54)
    d_right = math.radians(92.46)
    
    for dist in [40, 50, 60, 70]:
        val_str = str(dist)
        # Left edge board
        lx = d_cx + dist * math.cos(d_left)
        ly = d_cy + dist * math.sin(d_left)
        ang_left = d_left + math.pi/2
        add_box_local(lx, ly, 0.3, 0.55, 0.1, 0.45, 0, rx=math.radians(-15), rz=ang_left)
        add_box_local(lx, ly - 0.052 * math.cos(ang_left), 0.305, 0.51, 0.005, 0.41, 2, rx=math.radians(-15), rz=ang_left) # Red face
        add_3d_digit(lx, ly - 0.058 * math.cos(ang_left), 0.16, val_str, ang_left, 1, scale=0.18) # Glowing white digit
        add_box_local(lx, ly, 0.535, 0.52, 0.04, 0.03, 1, rx=math.radians(-15), rz=ang_left) # Glowing LED light bar on top
        
        # Right edge board
        rx = d_cx + dist * math.cos(d_right)
        ry = d_cy + dist * math.sin(d_right)
        ang_right = d_right + math.pi/2
        add_box_local(rx, ry, 0.3, 0.55, 0.1, 0.45, 0, rx=math.radians(-15), rz=ang_right)
        add_box_local(rx, ry - 0.052 * math.cos(ang_right), 0.305, 0.51, 0.005, 0.41, 2, rx=math.radians(-15), rz=ang_right) # Red face
        add_3d_digit(rx, ry - 0.058 * math.cos(ang_right), 0.16, val_str, ang_right, 1, scale=0.18) # Glowing white digit
        add_box_local(rx, ry, 0.535, 0.52, 0.04, 0.03, 1, rx=math.radians(-15), rz=ang_right) # Glowing LED light bar on top

    # 3. Javelin Distance Boards: 60m, 70m, 80m
    jav_cx, jav_cy = -10.0, 50.195
    jav_left = math.radians(-104.48)
    jav_right = math.radians(-75.52)
    
    for dist in [60, 70, 80]:
        val_str = str(dist)
        # Left edge board
        lx = jav_cx + dist * math.cos(jav_left)
        ly = jav_cy + dist * math.sin(jav_left)
        ang_left = jav_left + math.pi/2
        add_box_local(lx, ly, 0.3, 0.55, 0.1, 0.45, 0, rx=math.radians(-15), rz=ang_left)
        add_box_local(lx, ly - 0.052 * math.cos(ang_left), 0.305, 0.51, 0.005, 0.41, 2, rx=math.radians(-15), rz=ang_left) # Red face
        add_3d_digit(lx, ly - 0.058 * math.cos(ang_left), 0.16, val_str, ang_left, 1, scale=0.18) # Glowing white digit
        add_box_local(lx, ly, 0.535, 0.52, 0.04, 0.03, 1, rx=math.radians(-15), rz=ang_left) # Glowing LED light bar on top
        
        # Right edge board
        rx = jav_cx + dist * math.cos(jav_right)
        ry = jav_cy + dist * math.sin(jav_right)
        ang_right = jav_right + math.pi/2
        add_box_local(rx, ry, 0.3, 0.55, 0.1, 0.45, 0, rx=math.radians(-15), rz=ang_right)
        add_box_local(rx, ry - 0.052 * math.cos(ang_right), 0.305, 0.51, 0.005, 0.41, 2, rx=math.radians(-15), rz=ang_right) # Red face
        add_3d_digit(rx, ry - 0.058 * math.cos(ang_right), 0.16, val_str, ang_right, 1, scale=0.18) # Glowing white digit
        add_box_local(rx, ry, 0.535, 0.52, 0.04, 0.03, 1, rx=math.radians(-15), rz=ang_right) # Glowing LED light bar on top

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_red)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj



def add_flat_digit(verts, faces, face_mats, cx, cy, cz, val_char, angle, mat_idx, scale=0.8):
    cos_a = math.cos(angle)
    sin_a = math.sin(angle)
    seg_w = 0.1 * scale
    seg_t = 0.02 * scale
    segments = {
        '0': [1, 1, 1, 1, 1, 1, 0], '1': [0, 1, 1, 0, 0, 0, 0], '2': [1, 1, 0, 1, 1, 0, 1],
        '3': [1, 1, 1, 1, 0, 0, 1], '4': [0, 1, 1, 0, 0, 1, 1], '5': [1, 0, 1, 1, 0, 1, 1],
        '6': [1, 0, 1, 1, 1, 1, 1], '7': [1, 1, 1, 0, 0, 0, 0], '8': [1, 1, 1, 1, 1, 1, 1],
        '9': [1, 1, 1, 1, 0, 1, 1]
    }
    if val_char not in segments: return
    segs = segments[val_char]
    
    seg_coords = [
        (0.0, seg_w, seg_w, seg_t),         # a
        (seg_w/2, seg_w/2, seg_t, seg_w),   # b
        (seg_w/2, -seg_w/2, seg_t, seg_w),  # c
        (0.0, -seg_w, seg_w, seg_t),        # d
        (-seg_w/2, -seg_w/2, seg_t, seg_w), # e
        (-seg_w/2, seg_w/2, seg_t, seg_w),  # f
        (0.0, 0.0, seg_w, seg_t)            # g
    ]
    
    for s_idx, active in enumerate(segs):
        if not active: continue
        sc = seg_coords[s_idx]
        clx = sc[0]
        cly = sc[1]
        lx = sc[2]
        ly = sc[3]
        lz = 0.002
        
        rx_val = clx * cos_a - cly * sin_a
        ry_val = clx * sin_a + cly * cos_a
        
        v_off = len(verts)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            vx = lv[0] * cos_a - lv[1] * sin_a
            vy = lv[0] * sin_a + lv[1] * cos_a
            verts.append((cx + rx_val + vx, cy + ry_val + vy, cz + lv[2]))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

def add_vertical_digit(verts, faces, face_mats, cx, cy, cz, val_char, sign, mat_idx, scale=0.8):
    seg_w = 0.15 * scale
    seg_t = 0.03 * scale
    segments = {
        '0': [1, 1, 1, 1, 1, 1, 0], '1': [0, 1, 1, 0, 0, 0, 0], '2': [1, 1, 0, 1, 1, 0, 1],
        '3': [1, 1, 1, 1, 0, 0, 1], '4': [0, 1, 1, 0, 0, 1, 1], '5': [1, 0, 1, 1, 0, 1, 1],
        '6': [1, 0, 1, 1, 1, 1, 1], '7': [1, 1, 1, 0, 0, 0, 0], '8': [1, 1, 1, 1, 1, 1, 1],
        '9': [1, 1, 1, 1, 0, 1, 1]
    }
    if val_char not in segments: return
    segs = segments[val_char]
    
    seg_coords = [
        (0.0, seg_w, seg_w, seg_t),         # a
        (seg_w/2, seg_w/2, seg_t, seg_w),   # b
        (seg_w/2, -seg_w/2, seg_t, seg_w),  # c
        (0.0, -seg_w, seg_w, seg_t),        # d
        (-seg_w/2, -seg_w/2, seg_t, seg_w), # e
        (-seg_w/2, seg_w/2, seg_t, seg_w),  # f
        (0.0, 0.0, seg_w, seg_t)            # g
    ]
    
    for s_idx, active in enumerate(segs):
        if not active: continue
        sc = seg_coords[s_idx]
        clx = sc[0]
        clz = sc[1]
        lx = sc[2]
        lz = sc[3]
        ly = 0.02
        
        v_off = len(verts)
        bx, by, bz = cx + clx, cy - (ly/2 + 0.01) * sign, cz + clz
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

def create_track_lane_numbers(name, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.052 # slightly above track surface
    
    # 100m start line lanes numbers
    for i in range(9):
        x_lane = - (36.5 + (i + 0.5) * 1.22)
        val_char = str(i + 1)
        add_flat_digit(verts, faces, face_mats, x_lane, 59.2, z, val_char, 0.0, 0, scale=0.8)
        
    # finish line lanes numbers
    for i in range(9):
        x_lane = - (36.5 + (i + 0.5) * 1.22)
        val_char = str(i + 1)
        add_flat_digit(verts, faces, face_mats, x_lane, -44.0, z, val_char, 0.0, 0, scale=0.8)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_lines)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_tv_cameras(name, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.05
    
    def add_box(lx, ly, lz, sx, sy, sz, mat):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    camera_positions = [
        (-32.0, 30.0), (-32.0, -30.0), (32.0, 30.0)
    ]
    for px, py in camera_positions:
        # Tripod legs
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px, py, z + 1.2), 0.02, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px - 0.2, py - 0.2, z), 0.015, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px + 0.2, py - 0.2, z), 0.015, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px, py + 0.28, z), 0.015, steps=4)
        
        # Camera body
        add_box(0.18, 0.26, 0.16, px, py, z + 1.28, 0)
        # Zoom lens
        add_box(0.08, 0.08, 0.24, px, py - 0.18, z + 1.28, 0)
        # Red recording tally light
        add_box(0.02, 0.02, 0.02, px, py - 0.31, z + 1.3, 1)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_skycam_system(name, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    # 1. 4 Suspension Cables (index 0 - metal)
    attachment_points = [
        (65.0, 95.0, 28.0),
        (-65.0, 95.0, 28.0),
        (-65.0, -95.0, 28.0),
        (65.0, -95.0, 28.0)
    ]
    cx, cy, cz = 0.0, 0.0, 18.0
    
    for pt in attachment_points:
        add_cylinder_between_points(verts, faces, face_mats, 0, pt, (cx, cy, cz), 0.015, steps=3)
        
    def add_box_local(lx, ly, lz, sx, sy, sz, mat):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    # 2. Camera Pod Housing / Outer Frame
    add_box_local(0.6, 0.6, 0.3, cx, cy, cz, 0)
    add_box_local(0.45, 0.45, 0.2, cx, cy, cz, 0)
    
    # 3. Gimbal Yoke / Bracket
    add_box_local(0.06, 0.1, 0.30, cx - 0.25, cy, cz - 0.25, 0)
    add_box_local(0.06, 0.1, 0.30, cx + 0.25, cy, cz - 0.25, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx - 0.25, cy, cz - 0.35), (cx + 0.25, cy, cz - 0.35), 0.04, steps=4)
    
    # 4. Camera Body & Lens
    add_box_local(0.32, 0.28, 0.25, cx, cy, cz - 0.35, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0,
                                 (cx, cy - 0.1, cz - 0.35),
                                 (cx, cy - 0.3, cz - 0.45),
                                 0.08, steps=6)
    add_box_local(0.04, 0.01, 0.04, cx, cy - 0.31, cz - 0.45, 1)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def add_lowpoly_human(verts, faces, face_mats, x, y, z, rot_z, vest_mat_idx, pants_mat_idx, skin_mat_idx, hair_mat_idx):
    cos_a = math.cos(rot_z)
    sin_a = math.sin(rot_z)
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = lv[0] * cos_a - lv[1] * sin_a
            ry = lv[0] * sin_a + lv[1] * cos_a
            verts.append((x + bx + rx, y + by + ry, z + bz + lv[2]))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # Left leg
    add_box(-0.07, 0, 0.375, 0.08, 0.08, 0.75, pants_mat_idx)
    # Right leg
    add_box(0.07, 0, 0.375, 0.08, 0.08, 0.75, pants_mat_idx)
    # Torso
    add_box(0, 0, 1.05, 0.25, 0.15, 0.6, vest_mat_idx)
    # Left arm
    add_box(-0.16, 0, 1.025, 0.07, 0.07, 0.65, vest_mat_idx)
    # Right arm
    add_box(0.16, 0, 1.025, 0.07, 0.07, 0.65, vest_mat_idx)
    # Head
    add_box(0, 0, 1.43, 0.16, 0.16, 0.16, skin_mat_idx)
    # Hair/Cap
    add_box(0, 0.02, 1.52, 0.18, 0.18, 0.05, hair_mat_idx)

def create_field_staff(name, material_metal, material_blue, material_red, material_orange, material_concrete, material_skin):
    verts = []
    faces = []
    face_mats = []
    
    # 0: material_metal
    # 1: material_blue
    # 2: material_red
    # 3: material_orange (security vest)
    # 4: material_concrete
    # 5: material_skin
    
    # 1. Security guards at South gate
    add_lowpoly_human(verts, faces, face_mats, -2.5, 94.0, 0.5, 0.0, 3, 0, 5, 0)
    add_lowpoly_human(verts, faces, face_mats, 2.5, 94.0, 0.5, 0.0, 3, 0, 5, 0)
    
    # 2. Finish line officials
    add_lowpoly_human(verts, faces, face_mats, -34.5, -45.0, 0.05, math.pi/2, 2, 1, 5, 0)
    
    # 3. Sand pit crew raker
    add_lowpoly_human(verts, faces, face_mats, -53.2, 24.5, 0.05, 0.0, 1, 0, 5, 0)
    
    # 4. High jump judge
    add_lowpoly_human(verts, faces, face_mats, -4.5, 52.8, 0.05, -math.pi/4, 2, 4, 5, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)     # 0
    obj.data.materials.append(material_blue)      # 1
    obj.data.materials.append(material_red)       # 2
    obj.data.materials.append(material_orange)    # 3
    obj.data.materials.append(material_concrete)  # 4
    obj.data.materials.append(material_skin)      # 5
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj



def add_flat_digit(verts, faces, face_mats, cx, cy, cz, val_char, angle, mat_idx, scale=0.8):
    cos_a = math.cos(angle)
    sin_a = math.sin(angle)
    seg_w = 0.1 * scale
    seg_t = 0.02 * scale
    segments = {
        '0': [1, 1, 1, 1, 1, 1, 0], '1': [0, 1, 1, 0, 0, 0, 0], '2': [1, 1, 0, 1, 1, 0, 1],
        '3': [1, 1, 1, 1, 0, 0, 1], '4': [0, 1, 1, 0, 0, 1, 1], '5': [1, 0, 1, 1, 0, 1, 1],
        '6': [1, 0, 1, 1, 1, 1, 1], '7': [1, 1, 1, 0, 0, 0, 0], '8': [1, 1, 1, 1, 1, 1, 1],
        '9': [1, 1, 1, 1, 0, 1, 1]
    }
    if val_char not in segments: return
    segs = segments[val_char]
    
    seg_coords = [
        (0.0, seg_w, seg_w, seg_t),         # a
        (seg_w/2, seg_w/2, seg_t, seg_w),   # b
        (seg_w/2, -seg_w/2, seg_t, seg_w),  # c
        (0.0, -seg_w, seg_w, seg_t),        # d
        (-seg_w/2, -seg_w/2, seg_t, seg_w), # e
        (-seg_w/2, seg_w/2, seg_t, seg_w),  # f
        (0.0, 0.0, seg_w, seg_t)            # g
    ]
    
    for s_idx, active in enumerate(segs):
        if not active: continue
        sc = seg_coords[s_idx]
        clx = sc[0]
        cly = sc[1]
        lx = sc[2]
        ly = sc[3]
        lz = 0.002
        
        rx_val = clx * cos_a - cly * sin_a
        ry_val = clx * sin_a + cly * cos_a
        
        v_off = len(verts)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            vx = lv[0] * cos_a - lv[1] * sin_a
            vy = lv[0] * sin_a + lv[1] * cos_a
            verts.append((cx + rx_val + vx, cy + ry_val + vy, cz + lv[2]))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

def add_vertical_digit(verts, faces, face_mats, cx, cy, cz, val_char, sign, mat_idx, scale=0.8):
    seg_w = 0.15 * scale
    seg_t = 0.03 * scale
    segments = {
        '0': [1, 1, 1, 1, 1, 1, 0], '1': [0, 1, 1, 0, 0, 0, 0], '2': [1, 1, 0, 1, 1, 0, 1],
        '3': [1, 1, 1, 1, 0, 0, 1], '4': [0, 1, 1, 0, 0, 1, 1], '5': [1, 0, 1, 1, 0, 1, 1],
        '6': [1, 0, 1, 1, 1, 1, 1], '7': [1, 1, 1, 0, 0, 0, 0], '8': [1, 1, 1, 1, 1, 1, 1],
        '9': [1, 1, 1, 1, 0, 1, 1]
    }
    if val_char not in segments: return
    segs = segments[val_char]
    
    seg_coords = [
        (0.0, seg_w, seg_w, seg_t),         # a
        (seg_w/2, seg_w/2, seg_t, seg_w),   # b
        (seg_w/2, -seg_w/2, seg_t, seg_w),  # c
        (0.0, -seg_w, seg_w, seg_t),        # d
        (-seg_w/2, -seg_w/2, seg_t, seg_w), # e
        (-seg_w/2, seg_w/2, seg_t, seg_w),  # f
        (0.0, 0.0, seg_w, seg_t)            # g
    ]
    
    for s_idx, active in enumerate(segs):
        if not active: continue
        sc = seg_coords[s_idx]
        clx = sc[0]
        clz = sc[1]
        lx = sc[2]
        lz = sc[3]
        ly = 0.02
        
        v_off = len(verts)
        bx, by, bz = cx + clx, cy - (ly/2 + 0.01) * sign, cz + clz
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
            
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

def create_track_lane_numbers(name, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.052 # slightly above track surface
    
    # 100m start line lanes numbers
    for i in range(9):
        x_lane = - (36.5 + (i + 0.5) * 1.22)
        val_char = str(i + 1)
        add_flat_digit(verts, faces, face_mats, x_lane, 59.2, z, val_char, 0.0, 0, scale=0.8)
        
    # finish line lanes numbers
    for i in range(9):
        x_lane = - (36.5 + (i + 0.5) * 1.22)
        val_char = str(i + 1)
        add_flat_digit(verts, faces, face_mats, x_lane, -44.0, z, val_char, 0.0, 0, scale=0.8)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_lines)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_tv_cameras(name, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    z = 0.05
    
    def add_box(lx, ly, lz, sx, sy, sz, mat):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    camera_positions = [
        (-32.0, 30.0), (-32.0, -30.0), (32.0, 30.0)
    ]
    for px, py in camera_positions:
        # Tripod legs
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px, py, z + 1.2), 0.02, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px - 0.2, py - 0.2, z), 0.015, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px + 0.2, py - 0.2, z), 0.015, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, z), (px, py + 0.28, z), 0.015, steps=4)
        
        # Camera body
        add_box(0.18, 0.26, 0.16, px, py, z + 1.28, 0)
        # Zoom lens
        add_box(0.08, 0.08, 0.24, px, py - 0.18, z + 1.28, 0)
        # Red recording tally light
        add_box(0.02, 0.02, 0.02, px, py - 0.31, z + 1.3, 1)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_skycam_system(name, material_metal, material_light):
    verts = []
    faces = []
    face_mats = []
    
    # 1. 4 Suspension Cables (index 0 - metal)
    attachment_points = [
        (65.0, 95.0, 28.0),
        (-65.0, 95.0, 28.0),
        (-65.0, -95.0, 28.0),
        (65.0, -95.0, 28.0)
    ]
    cx, cy, cz = 0.0, 0.0, 18.0
    
    for pt in attachment_points:
        add_cylinder_between_points(verts, faces, face_mats, 0, pt, (cx, cy, cz), 0.015, steps=3)
        
    def add_box_local(lx, ly, lz, sx, sy, sz, mat):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((sx + dx, sy + dy, sz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat)
        
    # 2. Camera Pod Housing / Outer Frame
    add_box_local(0.6, 0.6, 0.3, cx, cy, cz, 0)
    add_box_local(0.45, 0.45, 0.2, cx, cy, cz, 0)
    
    # 3. Gimbal Yoke / Bracket
    add_box_local(0.06, 0.1, 0.30, cx - 0.25, cy, cz - 0.25, 0)
    add_box_local(0.06, 0.1, 0.30, cx + 0.25, cy, cz - 0.25, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx - 0.25, cy, cz - 0.35), (cx + 0.25, cy, cz - 0.35), 0.04, steps=4)
    
    # 4. Camera Body & Lens
    add_box_local(0.32, 0.28, 0.25, cx, cy, cz - 0.35, 0)
    add_cylinder_between_points(verts, faces, face_mats, 0,
                                 (cx, cy - 0.1, cz - 0.35),
                                 (cx, cy - 0.3, cz - 0.45),
                                 0.08, steps=6)
    add_box_local(0.04, 0.01, 0.04, cx, cy - 0.31, cz - 0.45, 1)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj

def add_lowpoly_human(verts, faces, face_mats, x, y, z, rot_z, vest_mat_idx, pants_mat_idx, skin_mat_idx, hair_mat_idx):
    cos_a = math.cos(rot_z)
    sin_a = math.sin(rot_z)
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = lv[0] * cos_a - lv[1] * sin_a
            ry = lv[0] * sin_a + lv[1] * cos_a
            verts.append((x + bx + rx, y + by + ry, z + bz + lv[2]))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # Left leg
    add_box(-0.07, 0, 0.375, 0.08, 0.08, 0.75, pants_mat_idx)
    # Right leg
    add_box(0.07, 0, 0.375, 0.08, 0.08, 0.75, pants_mat_idx)
    # Torso
    add_box(0, 0, 1.05, 0.25, 0.15, 0.6, vest_mat_idx)
    # Left arm
    add_box(-0.16, 0, 1.025, 0.07, 0.07, 0.65, vest_mat_idx)
    # Right arm
    add_box(0.16, 0, 1.025, 0.07, 0.07, 0.65, vest_mat_idx)
    # Head
    add_box(0, 0, 1.43, 0.16, 0.16, 0.16, skin_mat_idx)
    # Hair/Cap
    add_box(0, 0.02, 1.52, 0.18, 0.18, 0.05, hair_mat_idx)

def create_field_staff(name, material_metal, material_blue, material_red, material_orange, material_concrete, material_skin):
    verts = []
    faces = []
    face_mats = []
    
    # 0: material_metal
    # 1: material_blue
    # 2: material_red
    # 3: material_orange (security vest)
    # 4: material_concrete
    # 5: material_skin
    
    # 1. Security guards at South gate
    add_lowpoly_human(verts, faces, face_mats, -2.5, 94.0, 0.5, 0.0, 3, 0, 5, 0)
    add_lowpoly_human(verts, faces, face_mats, 2.5, 94.0, 0.5, 0.0, 3, 0, 5, 0)
    
    # 2. Finish line officials
    add_lowpoly_human(verts, faces, face_mats, -34.5, -45.0, 0.05, math.pi/2, 2, 1, 5, 0)
    
    # 3. Sand pit crew raker
    add_lowpoly_human(verts, faces, face_mats, -53.2, 24.5, 0.05, 0.0, 1, 0, 5, 0)
    
    # 4. High jump judge
    add_lowpoly_human(verts, faces, face_mats, -4.5, 52.8, 0.05, -math.pi/4, 2, 4, 5, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)     # 0
    obj.data.materials.append(material_blue)      # 1
    obj.data.materials.append(material_red)       # 2
    obj.data.materials.append(material_orange)    # 3
    obj.data.materials.append(material_concrete)  # 4
    obj.data.materials.append(material_skin)      # 5
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


# ==========================================
# SURROUNDINGS EXPANSION & PREMIUM UPGRADES
# ==========================================

def create_mowing_stripes(name, material_grass_dark):
    verts = []
    faces = []
    stripe_w = 7.0
    z_floor = 0.052
    for i in range(-5, 6, 2):
        cy = i * 8.0
        y_min = max(cy - stripe_w/2, -42.195)
        y_max = min(cy + stripe_w/2, 42.195)
        if y_min < y_max:
            v_off = len(verts)
            verts.append((-36.5, y_min, z_floor))
            verts.append((36.5, y_min, z_floor))
            verts.append((36.5, y_max, z_floor))
            verts.append((-36.5, y_max, z_floor))
            faces.append((v_off + 0, v_off + 1, v_off + 2, v_off + 3))
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_grass_dark)
    return obj

def create_field_sprinklers(name, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    steps = 20
    rx, ry = 36.5, 78.695
    for j in range(steps):
        angle = 2 * math.pi * j / steps
        px, py = get_stadium_point(angle, rx - 0.2, ry - 0.2)
        add_box_local(px, py, 0.05, 0.08, 0.08, 0.12, 0)
        add_box_local(px, py, 0.12, 0.02, 0.02, 0.04, 0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_holographic_hud(name, material_neon, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    steps = 32
    radius = 12.0
    hz = 15.0
    for j in range(steps):
        angle1 = 2 * math.pi * j / steps
        angle2 = 2 * math.pi * (j + 1) / steps
        x1, y1 = radius * math.cos(angle1), radius * math.sin(angle1)
        x2, y2 = radius * math.cos(angle2), radius * math.sin(angle2)
        add_cylinder_between_points(verts, faces, face_mats, 0, (x1, y1, hz), (x2, y2, hz), 0.1, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 0, (x1, y1, hz + 0.5), (x2, y2, hz + 0.5), 0.04, steps=3)
        
    add_box_local(0.0, 0.0, hz + 0.25, 4.0, 1.0, 0.05, 1)
    add_box_local(-10.0, 0.0, hz, 2.0, 1.5, 0.1, 0)
    add_box_local(10.0, 0.0, hz, 2.0, 1.5, 0.1, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_neon)
    obj.data.materials.append(material_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_warmup_track(name, material_tartan, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    tx, ty, tz = 75.0, 0.0, 0.06
    track_w = 4 * 1.22
    add_box_local(tx, ty, tz - 0.01, track_w, 60.0, 0.02, 0)
    for i in range(5):
        lx = tx - track_w/2 + i * 1.22
        add_box_local(lx, ty, tz, 0.05, 60.0, 0.005, 1)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_tartan)
    obj.data.materials.append(material_lines)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_broadcast_hub(name, material_metal, material_light, material_blue):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    def add_cone_local(bx, by, bz, r_base, h, mat_idx, steps=8):
        v_off = len(verts)
        verts.append((bx, by, bz + h))
        for s in range(steps):
            ang = 2 * math.pi * s / steps
            verts.append((bx + r_base * math.cos(ang), by + r_base * math.sin(ang), bz))
        for s in range(steps):
            ns = (s + 1) % steps
            faces.append((v_off + 0, v_off + 1 + s, v_off + 1 + ns))
            face_mats.append(mat_idx)
        bot_face = []
        for s in range(steps):
            bot_face.append(v_off + 1 + (steps - 1 - s))
        faces.append(tuple(bot_face))
        face_mats.append(mat_idx)
        
    cx, cy = 25.0, -115.0
    cz = get_terrain_height(cx, cy)
    for dx in [-3.5, 3.5]:
        vx = cx + dx
        add_box_local(vx, cy, cz + 1.2, 2.2, 5.5, 2.2, 2)
        add_box_local(vx, cy + 2.0, cz + 0.9, 2.22, 1.2, 1.4, 0)
        for wx in [-1.0, 1.0]:
            for wy in [-1.8, 1.8]:
                add_sphere_ellipsoid(verts, faces, face_mats, 0, (vx + wx, cy + wy, cz + 0.4), (0.4, 0.15, 0.4), rings=3, segments=4)
        add_box_local(vx, cy - 1.0, cz + 2.35, 0.08, 0.08, 0.6, 0)
        add_cone_local(vx, cy - 1.0, cz + 2.65, 0.6, 0.4, 0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_blue)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_fanzone(name, material_concrete, material_metal, material_light, material_wood, material_blue, material_orange):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = -75.0, -90.0
    cz = get_terrain_height(cx, cy)
    for idx, (dx, dy, rz, col_idx) in enumerate([(-6.0, 5.0, 0.2, 5), (6.0, 5.0, -0.2, 6), (0.0, 11.0, 0.0, 4)]):
        vx = cx + dx
        vy = cy + dy
        add_box_local(vx, vy, cz + 1.2, 2.2, 4.8, 2.0, col_idx)
        add_box_local(vx + (0.9 if dx < 0 else -0.9), vy, cz + 1.3, 0.08, 2.2, 0.8, 1)
        add_box_local(vx + (1.1 if dx < 0 else -1.1), vy, cz + 1.8, 0.4, 2.4, 0.04, 2)
        for wx in [-1.0, 1.0]:
            for wy in [-1.5, 1.5]:
                add_sphere_ellipsoid(verts, faces, face_mats, 1, (vx + wx, vy + wy, cz + 0.35), (0.35, 0.15, 0.35), rings=3, segments=4)
                
    for tx_idx in range(2):
        for ty_idx in range(3):
            tx_pos = cx - 5.0 + tx_idx * 10.0
            ty_pos = cy - 4.0 - ty_idx * 4.0
            add_box_local(tx_pos, ty_pos, cz + 0.72, 1.2, 1.8, 0.04, 3)
            add_box_local(tx_pos - 0.5, ty_pos - 0.8, cz + 0.34, 0.08, 0.08, 0.68, 1)
            add_box_local(tx_pos + 0.5, ty_pos - 0.8, cz + 0.34, 0.08, 0.08, 0.68, 1)
            add_box_local(tx_pos - 0.5, ty_pos + 0.8, cz + 0.34, 0.08, 0.08, 0.68, 1)
            add_box_local(tx_pos + 0.5, ty_pos + 0.8, cz + 0.34, 0.08, 0.08, 0.68, 1)
            add_box_local(tx_pos - 0.75, ty_pos, cz + 0.42, 0.28, 1.8, 0.04, 3)
            add_box_local(tx_pos + 0.75, ty_pos, cz + 0.42, 0.28, 1.8, 0.04, 3)
            
    sc_x, sc_y, sc_z = cx, cy - 20.0, cz
    add_box_local(sc_x - 4.5, sc_y, sc_z + 4.5, 0.15, 0.15, 9.0, 1)
    add_box_local(sc_x + 4.5, sc_y, sc_z + 4.5, 0.15, 0.15, 9.0, 1)
    add_box_local(sc_x, sc_y, sc_z + 6.0, 8.4, 0.4, 4.6, 1)
    add_box_local(sc_x, sc_y - 0.21, sc_z + 6.0, 8.0, 0.02, 4.2, 2)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blue)
    obj.data.materials.append(material_orange)
    mat_red = bpy.data.materials.get("Flower_Red")
    if not mat_red:
        mat_red = bpy.data.materials.get("Stadium_Seat_Red")
    if mat_red:
        obj.data.materials.append(mat_red)
    else:
        obj.data.materials.append(material_blue)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_helipad(name, material_concrete, material_lines, material_led_g):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = 75.0, 80.0
    cz = get_terrain_height(cx, cy)
    v_start = len(verts)
    verts.append((cx, cy, cz + 0.02))
    for s in range(32):
        ang = 2 * math.pi * s / 32
        verts.append((cx + 8.0 * math.cos(ang), cy + 8.0 * math.sin(ang), cz + 0.02))
    for s in range(32):
        ns = (s + 1) % 32
        faces.append((v_start, v_start + 1 + s, v_start + 1 + ns))
        face_mats.append(0)
        
    add_box_local(cx - 1.2, cy, cz + 0.03, 0.4, 3.2, 0.005, 1)
    add_box_local(cx + 1.2, cy, cz + 0.03, 0.4, 3.2, 0.005, 1)
    add_box_local(cx, cy, cz + 0.03, 2.0, 0.4, 0.005, 1)
    
    for s in range(12):
        ang = 2 * math.pi * s / 12
        lx = cx + 7.8 * math.cos(ang)
        ly = cy + 7.8 * math.sin(ang)
        add_box_local(lx, ly, cz + 0.05, 0.15, 0.15, 0.08, 2)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_lines)
    obj.data.materials.append(material_led_g)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_ev_hub(name, material_concrete, material_led_g, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx):
        v_off = len(verts)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            verts.append((bx + dx, by + dy, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = -75.0, 80.0
    cz = get_terrain_height(cx, cy)
    for i in range(4):
        px = cx - 4.5 + i * 3.0
        add_box_local(px, cy, cz + 0.01, 2.4, 5.0, 0.01, 1)
        add_box_local(px, cy + 2.2, cz + 0.6, 0.3, 0.3, 1.2, 2)
        add_box_local(px, cy + 2.03, cz + 0.8, 0.12, 0.02, 0.2, 1)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_led_g)
    obj.data.materials.append(material_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_monorail_system(name, material_concrete, material_metal, material_glass, material_neon_cyan, material_red_light, material_green_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box_local(bx, by, bz, lx, ly, lz, mat_idx, rz_rot=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz_rot), math.sin(rz_rot)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    rz = 6.0
    track_radius = 140.0
    
    # 1. Closed-loop Circular Track Beam (concrete, index 0; metal rail, index 1)
    for s in range(64):
        ang1 = s * 2 * math.pi / 64
        ang2 = (s + 1) * 2 * math.pi / 64
        cx1, cy1 = track_radius * math.cos(ang1), track_radius * math.sin(ang1)
        cx2, cy2 = track_radius * math.cos(ang2), track_radius * math.sin(ang2)
        mx, my = (cx1 + cx2)/2, (cy1 + cy2)/2
        segment_len = math.hypot(cx2 - cx1, cy2 - cy1) + 0.15
        segment_ang = math.atan2(cy2 - cy1, cx2 - cx1)
        add_box_local(mx, my, rz, segment_len, 0.6, 0.8, 0, rz_rot=segment_ang)
        add_box_local(mx, my, rz + 0.45, segment_len, 0.2, 0.1, 1, rz_rot=segment_ang)
        
        # Conductor rail (catenary power lines) along the inner side of track
        cond_radius = track_radius - 0.45
        cond_x1, cond_y1 = cond_radius * math.cos(ang1), cond_radius * math.sin(ang1)
        cond_x2, cond_y2 = cond_radius * math.cos(ang2), cond_radius * math.sin(ang2)
        cond_mx, cond_my = (cond_x1 + cond_x2)/2, (cond_y1 + cond_y2)/2
        cond_len = math.hypot(cond_x2 - cond_x1, cond_y2 - cond_y1) + 0.05
        add_box_local(cond_mx, cond_my, rz - 0.15, cond_len, 0.06, 0.06, 1, rz_rot=segment_ang)
        
        # Conductor brackets extending from concrete track beam to rail at every support col (s % 3 == 0)
        if s % 3 == 0:
            br_x = (track_radius - 0.22) * math.cos(ang1)
            br_y = (track_radius - 0.22) * math.sin(ang1)
            add_box_local(br_x, br_y, rz - 0.15, 0.45, 0.1, 0.08, 1, rz_rot=ang1)
            
        # Expansion joints: wrapping metal band at regular intervals
        if s % 8 == 0:
            add_box_local(cx1, cy1, rz, 0.08, 0.64, 0.84, 1, rz_rot=ang1)
        
    # 2. Support Columns adapting to terrain height with structural base gussets
    for s in range(0, 64, 3):
        ang = s * 2 * math.pi / 64
        cx = track_radius * math.cos(ang)
        cy = track_radius * math.sin(ang)
        cz_base = get_terrain_height(cx, cy)
        col_h = rz - 0.4 - cz_base
        if col_h > 0:
            add_box_local(cx, cy, cz_base + col_h/2, 1.2, 1.2, col_h, 0)
            add_box_local(cx, cy, cz_base + 0.2, 2.2, 2.2, 0.4, 0)
            # Phase 10: Structural steel reinforcement base gusset plates (index 1 - metal)
            for dx_g, dy_g, lx_g, ly_g in [(-0.9, 0.0, 0.4, 0.16), (0.9, 0.0, 0.4, 0.16),
                                            (0.0, -0.9, 0.16, 0.4), (0.0, 0.9, 0.16, 0.4)]:
                add_box_local(cx + dx_g, cy + dy_g, cz_base + 0.5, lx_g, ly_g, 0.6, 1)
            
    # 2b. Aspect Light Signaling Posts
    for s in [4, 20, 36, 52]:
        ang = s * 2 * math.pi / 64
        sig_radius = track_radius - 2.2
        sx = sig_radius * math.cos(ang)
        sy = sig_radius * math.sin(ang)
        sz_base = get_terrain_height(sx, sy)
        sig_pole_h = rz + 1.2 - sz_base
        # Metal pole
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, sy, sz_base), (sx, sy, sz_base + sig_pole_h), 0.05, steps=4)
        # Signal housing box
        add_box_local(sx, sy, sz_base + sig_pole_h, 0.3, 0.3, 0.6, 1, rz_rot=ang)
        # Red light (top, index 4) and Green light (bottom, index 5)
        add_box_local(sx + 0.18 * math.cos(ang), sy + 0.18 * math.sin(ang), sz_base + sig_pole_h + 0.15, 0.08, 0.08, 0.08, 4, rz_rot=ang)
        add_box_local(sx + 0.18 * math.cos(ang), sy + 0.18 * math.sin(ang), sz_base + sig_pole_h - 0.15, 0.08, 0.08, 0.08, 5, rz_rot=ang)
            
    # 3. Station Platform (placed at x = 70.0, y = -121.24)
    st_x = 70.0
    st_y = -121.24
    plat_y = st_y - 2.6
    add_box_local(st_x, plat_y, rz - 0.2, 25.0, 4.0, 0.4, 0)
    add_box_local(st_x - 10.0, plat_y - 1.7, rz + 1.2, 0.12, 0.12, 3.2, 1)
    add_box_local(st_x + 10.0, plat_y - 1.7, rz + 1.2, 0.12, 0.12, 3.2, 1)
    add_box_local(st_x, plat_y, rz + 2.8, 24.0, 4.2, 0.05, 2)
    
    psd_y = plat_y + 1.95
    add_box_local(st_x, psd_y, rz + 1.0, 24.0, 0.1, 2.0, 2)
    for px in range(-12, 13, 3):
        add_box_local(st_x + px, psd_y, rz + 1.0, 0.15, 0.15, 2.0, 1)
        add_box_local(st_x + px, psd_y, rz + 2.0, 0.25, 0.25, 0.1, 1)
    
    # Glass elevator shaft and concrete staircase dynamically grounded
    elev_base_z = get_terrain_height(st_x - 11.0, plat_y)
    elev_h = rz - elev_base_z
    add_box_local(st_x - 11.0, plat_y, elev_base_z + elev_h / 2, 2.0, 2.0, elev_h, 2)
    add_box_local(st_x - 11.0, plat_y, rz + 0.2, 2.2, 2.2, 0.4, 1)
    for dx in [-1.0, 1.0]:
        for dy in [-1.0, 1.0]:
            add_cylinder_between_points(verts, faces, face_mats, 1, (st_x - 11.0 + dx, plat_y + dy, elev_base_z + 0.2), (st_x - 11.0 + dx, plat_y + dy, rz + 0.4), 0.08, steps=4)
            
    num_st_steps = 15
    step_width = 1.6
    st_base_z = get_terrain_height(st_x + 6.0, plat_y - 3.2)
    step_rise = (rz - st_base_z) / num_st_steps
    step_run = 0.4
    for s in range(num_st_steps):
        sx = st_x + 6.0 + s * step_run
        sy = plat_y - 3.2
        # Ground each step base to local terrain height, rising to platform level
        step_base = get_terrain_height(sx, sy)
        sz = step_base + s * (rz - step_base) / num_st_steps
        h_step = (rz - step_base) / num_st_steps
        add_box_local(sx, sy, sz + h_step / 2, step_run, step_width, h_step, 0)
        
    # Concrete landing connecting top of stairs to platform deck
    add_box_local(st_x + 6.0 + 14 * step_run, plat_y - 1.6, rz - 0.2, 2.0, 3.2, 0.4, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_neon_cyan)
    obj.data.materials.append(material_red_light)
    obj.data.materials.append(material_green_light)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_sakura_avenues(name, material_wood, material_blossom):
    verts = []
    faces = []
    face_mats = []
    
    positions = [
        (-82.0, -60.0), (-82.0, -20.0), (-82.0, 20.0), (-82.0, 60.0),
        (82.0, -60.0), (82.0, -20.0), (82.0, 20.0), (82.0, 60.0)
    ]
    for idx, (tx, ty) in enumerate(positions):
        add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, 0.05), (tx, ty, 2.5), 0.14, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, 2.2), (tx - 0.8, ty - 0.8, 3.2), 0.08, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 0, (tx, ty, 2.2), (tx + 0.8, ty + 0.8, 3.2), 0.08, steps=3)
        add_sphere_ellipsoid(verts, faces, face_mats, 1, (tx, ty, 3.2), (2.0, 2.0, 1.4), rings=4, segments=6)
        add_sphere_ellipsoid(verts, faces, face_mats, 1, (tx - 0.8, ty - 0.8, 3.4), (1.2, 1.2, 1.0), rings=3, segments=4)
        add_sphere_ellipsoid(verts, faces, face_mats, 1, (tx + 0.8, ty + 0.8, 3.4), (1.2, 1.2, 1.0), rings=3, segments=4)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_blossom)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_city_skyline(name, material_concrete, material_light, material_neon_cyan):
    # City skyline removed per user request to expand the park instead.
    return None

def create_warmup_stadium(name, cx, cy, material_tartan, material_grass, material_lines, material_concrete, material_metal, material_seat_red, material_seat_white, material_light):
    verts = []
    faces = []
    face_mats = []
    
    # helper for boxes
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((cx + bx + rx, cy + by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    L_straight = 35.0
    R_curve = 15.0
    # Inner track border is r_curve = 14.0, outer is 19.0.
    def get_track_point_local(t, r):
        semi_L = L_straight / 2.0
        P_straight = L_straight
        P_arc = math.pi * r
        P_total = 2 * P_straight + 2 * P_arc
        
        f1 = (L_straight / 2.0) / P_total
        f2 = (L_straight / 2.0 + P_arc) / P_total
        f3 = (1.5 * L_straight + P_arc) / P_total
        f4 = (1.5 * L_straight + 2 * P_arc) / P_total
        
        if t < f1:
            x = r
            y = (t / f1) * semi_L
        elif t < f2:
            t_curve = (t - f1) / (f2 - f1)
            theta = t_curve * math.pi
            x = r * math.cos(theta)
            y = semi_L + r * math.sin(theta)
        elif t < f3:
            t_str = (t - f2) / (f3 - f2)
            x = -r
            y = semi_L - t_str * L_straight
        elif t < f4:
            t_curve = (t - f3) / (f4 - f3)
            theta = math.pi + t_curve * math.pi
            x = r * math.cos(theta)
            y = -semi_L + r * math.sin(theta)
        else:
            t_str = (t - f4) / (1.0 - f4)
            x = r
            y = -semi_L + t_str * semi_L
        return x, y

    # Generate grass infield (r <= 14.0)
    steps = 64
    v_infield = len(verts)
    verts.append((cx, cy, 0.05)) # center point of infield
    for j in range(steps):
        angle_t = j / steps
        lx, ly = get_track_point_local(angle_t, 14.0)
        verts.append((cx + lx, cy + ly, 0.05))
    for j in range(steps):
        next_j = (j + 1) % steps
        faces.append((v_infield, v_infield + 1 + j, v_infield + 1 + next_j))
        face_mats.append(1) # material_grass
        
    # Generate tartan track (14.0 <= r <= 19.0)
    v_track = len(verts)
    for j in range(steps + 1):
        angle_t = (j % steps) / steps
        lx_in, ly_in = get_track_point_local(angle_t, 14.0)
        lx_out, ly_out = get_track_point_local(angle_t, 19.0)
        verts.append((cx + lx_in, cy + ly_in, 0.052))
        verts.append((cx + lx_out, cy + ly_out, 0.052))
    for j in range(steps):
        v0 = v_track + 2 * j
        v1 = v_track + 2 * j + 1
        v2 = v_track + 2 * (j + 1) + 1
        v3 = v_track + 2 * (j + 1)
        faces.append((v0, v1, v2, v3))
        face_mats.append(0) # material_tartan

    # Generate lane lines (white lines)
    for lane_idx in range(7):
        r_line = 14.0 + lane_idx * (5.0 / 6.0)
        v_line = len(verts)
        for j in range(steps + 1):
            angle_t = (j % steps) / steps
            lx1, ly1 = get_track_point_local(angle_t, r_line - 0.025)
            lx2, ly2 = get_track_point_local(angle_t, r_line + 0.025)
            verts.append((cx + lx1, cy + ly1, 0.054))
            verts.append((cx + lx2, cy + ly2, 0.054))
        for j in range(steps):
            v0 = v_line + 2 * j
            v1 = v_line + 2 * j + 1
            v2 = v_line + 2 * (j + 1) + 1
            v3 = v_line + 2 * (j + 1)
            faces.append((v0, v1, v2, v3))
            face_mats.append(2) # material_lines
            
    # Generate concrete curb at inner track edge (r = 14.0)
    for j in range(steps):
        angle_t1 = j / steps
        angle_t2 = (j + 1) / steps
        lx1, ly1 = get_track_point_local(angle_t1, 14.0)
        lx2, ly2 = get_track_point_local(angle_t2, 14.0)
        add_cylinder_between_points(verts, faces, face_mats, 3, (cx + lx1, cy + ly1, 0.05), (cx + lx2, cy + ly2, 0.05), 0.04, steps=3)

    # Mini Seating Stand on the West Side
    bx_stand = -25.0
    add_box(bx_stand, 0.0, 0.25, 4.0, 30.0, 0.5, 3) # concrete foundation
    for r in range(5):
        tz = 0.5 + r * 0.4
        tx = bx_stand - 1.0 + r * 0.5
        add_box(tx, 0.0, tz, 0.5, 28.0, 0.4, 3)
        for sy in range(-13, 14, 2):
            seat_mat = 5 if (sy % 4 == 0) else 6
            add_box(tx + 0.1, sy, tz + 0.3, 0.35, 0.35, 0.2, seat_mat)
    # Canopy roof
    add_box(bx_stand + 1.8, -14.0, 2.5, 0.1, 0.1, 5.0, 4)
    add_box(bx_stand + 1.8, 14.0, 2.5, 0.1, 0.1, 5.0, 4)
    add_box(bx_stand - 1.8, -14.0, 2.5, 0.1, 0.1, 5.0, 4)
    add_box(bx_stand - 1.8, 14.0, 2.5, 0.1, 0.1, 5.0, 4)
    add_box(bx_stand, 0.0, 5.0, 4.2, 30.0, 0.05, 3)

    # Floodlights
    for px, py in [(-22.0, -32.0), (22.0, -32.0), (-22.0, 32.0), (22.0, 32.0)]:
        add_box(px, py, 4.5, 0.2, 0.2, 9.0, 4)
        add_box(px, py, 9.05, 0.8, 0.8, 0.1, 3)
        for lx in [-0.2, 0.2]:
            for ly in [-0.2, 0.2]:
                add_box(px + lx, py + ly, 9.15, 0.15, 0.15, 0.1, 7)

    # Mini jumps (runway and sand pit)
    for y in range(-12, 12):
        add_box(9.0, y, 0.055, 1.2, 1.0, 0.005, 3)
    add_box(9.0, 14.0, 0.052, 2.0, 4.0, 0.01, 8)

    # 1. Shot Put throwing circle & sector on infield
    add_box(0.0, -8.0, 0.052, 2.13, 2.13, 0.005, 3) # Concrete circle
    add_box(0.0, -6.9, 0.08, 0.6, 0.12, 0.1, 2) # White stop board
    for s in range(15):
        t = s / 14.0
        dist = 3.0 + t * 15.0
        for side in [-1, 1]:
            ang = math.pi/2 + side * math.radians(34.92 / 2.0)
            sx = dist * math.cos(ang)
            sy = -8.0 + dist * math.sin(ang)
            add_box(sx, sy, 0.053, 0.08, 0.08, 0.005, 2) # Chalk lines

    # 2. Javelin runway & sector on infield
    for y in range(3, 10):
        add_box(0.0, y, 0.052, 1.2, 1.0, 0.005, 0) # Tartan runway
    add_box(0.0, 9.0, 0.053, 1.4, 0.08, 0.005, 2) # White arc
    for s in range(12):
        t = s / 11.0
        dist = t * 12.0
        for side in [-1, 1]:
            ang = math.pi/2 + side * math.radians(29.0 / 2.0)
            sx = dist * math.cos(ang)
            sy = 9.0 + dist * math.sin(ang)
            add_box(sx, sy, 0.053, 0.08, 0.08, 0.005, 2) # Chalk lines

    # 3. Hurdles on the back straightaway (local x = -16.5)
    for hy in [-10.0, -3.0, 4.0, 11.0]:
        hx = -16.5
        add_cylinder_between_points(verts, faces, face_mats, 4, (cx + hx - 0.5, cy + hy, 0.05), (cx + hx - 0.5, cy + hy, 0.85), 0.02, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 4, (cx + hx + 0.5, cy + hy, 0.05), (cx + hx + 0.5, cy + hy, 0.85), 0.02, steps=3)
        add_box(hx - 0.5, hy, 0.06, 0.1, 0.6, 0.02, 4)
        add_box(hx + 0.5, hy, 0.06, 0.1, 0.6, 0.02, 4)
        add_box(hx, hy, 0.85, 1.1, 0.04, 0.08, 2) # White crossbar
        add_box(hx, hy, 0.85, 1.1, 0.042, 0.04, 4) # Dark stripe accents

    # 4. Lane numbers at start line (y = -17.5)
    for l in range(6):
        lx = 14.0 + (l + 0.5) * (5.0 / 6.0)
        ly = -17.5
        if l == 0:
            add_box(lx, ly, 0.055, 0.1, 0.5, 0.005, 2)
        elif l == 1:
            add_box(lx, ly, 0.055, 0.3, 0.1, 0.005, 2)
            add_box(lx + 0.1, ly + 0.1, 0.055, 0.1, 0.2, 0.005, 2)
            add_box(lx - 0.1, ly - 0.1, 0.055, 0.1, 0.2, 0.005, 2)
        elif l == 2:
            add_box(lx, ly, 0.055, 0.3, 0.1, 0.005, 2)
            add_box(lx, ly - 0.2, 0.055, 0.3, 0.1, 0.005, 2)
            add_box(lx, ly + 0.2, 0.055, 0.3, 0.1, 0.005, 2)
            add_box(lx + 0.1, ly, 0.055, 0.1, 0.4, 0.005, 2)
        elif l == 3:
            add_box(lx, ly, 0.055, 0.1, 0.5, 0.005, 2)
            add_box(lx - 0.1, ly + 0.1, 0.055, 0.2, 0.1, 0.005, 2)
            add_box(lx - 0.15, ly, 0.055, 0.1, 0.3, 0.005, 2)
        elif l == 4:
            add_box(lx, ly, 0.055, 0.3, 0.1, 0.005, 2)
            add_box(lx - 0.1, ly + 0.1, 0.055, 0.1, 0.2, 0.005, 2)
            add_box(lx + 0.1, ly - 0.1, 0.055, 0.1, 0.2, 0.005, 2)
        else:
            add_box(lx, ly, 0.055, 0.3, 0.5, 0.005, 2)
            add_box(lx, ly, 0.056, 0.18, 0.38, 0.005, 0)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_tartan)       # 0
    obj.data.materials.append(material_grass)        # 1
    obj.data.materials.append(material_lines)        # 2
    obj.data.materials.append(material_concrete)     # 3
    obj.data.materials.append(material_metal)        # 4
    obj.data.materials.append(material_seat_red)     # 5
    obj.data.materials.append(material_seat_white)   # 6
    obj.data.materials.append(material_light)        # 7
    obj.data.materials.append(bpy.data.materials.get("Stadium_Sand") or material_tartan) # 8
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_futuristic_laboratory(name, cx, cy, material_concrete, material_glass, material_metal, material_neon_cyan, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((cx + bx + rx, cy + by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # 1. Raised concrete deck (radius 40m)
    v_deck = len(verts)
    steps = 32
    verts.append((cx, cy, 0.5))
    verts.append((cx, cy, 0.0))
    for s in range(steps):
        ang = 2 * math.pi * s / steps
        verts.append((cx + 40.0 * math.cos(ang), cy + 40.0 * math.sin(ang), 0.5))
        verts.append((cx + 40.0 * math.cos(ang), cy + 40.0 * math.sin(ang), 0.0))
    for s in range(steps):
        ns = (s + 1) % steps
        faces.append((v_deck, v_deck + 2 + 2*s, v_deck + 2 + 2*ns))
        face_mats.append(0)
        faces.append((v_deck + 1, v_deck + 3 + 2*ns, v_deck + 3 + 2*s))
        face_mats.append(0)
        faces.append((v_deck + 2 + 2*s, v_deck + 3 + 2*s, v_deck + 3 + 2*ns, v_deck + 2 + 2*ns))
        face_mats.append(0)
        
    add_box(0.0, -44.0, 0.2, 16.0, 8.0, 0.4, 0)
    add_box(0.0, -44.0, 0.35, 10.0, 4.0, 0.1, 3)
    for step in range(3):
        add_box(0.0, -48.0 - step * 0.4, 0.2 - step * 0.1, 12.0, 0.4, 0.2, 0)
        
    add_box(0.0, -40.5, 0.35, 12.0, 1.2, 0.3, 0)
    add_box(0.0, -41.3, 0.18, 12.0, 1.2, 0.3, 0)

    # 2. Curved glass dome (radius 26m, height 22m)
    d_steps = 16
    h_steps = 8
    v_dome = len(verts)
    for h in range(h_steps + 1):
        h_frac = h / h_steps
        phi = h_frac * (math.pi / 2)
        h_rad = 26.0 * math.cos(phi)
        h_z = 0.5 + 22.0 * math.sin(phi)
        for s in range(d_steps):
            ang = 2 * math.pi * s / d_steps
            verts.append((cx + h_rad * math.cos(ang), cy + h_rad * math.sin(ang), h_z))
            
    for h in range(h_steps):
        for s in range(d_steps):
            ns = (s + 1) % d_steps
            v0 = v_dome + h * d_steps + s
            v1 = v_dome + h * d_steps + ns
            v2 = v_dome + (h + 1) * d_steps + ns
            v3 = v_dome + (h + 1) * d_steps + s
            faces.append((v0, v1, v2, v3))
            face_mats.append(1)
            
    # 3. 6 external cyan neon structural support ribs
    for r_idx in range(6):
        r_ang = r_idx * 2 * math.pi / 6
        cos_r = math.cos(r_ang)
        sin_r = math.sin(r_ang)
        num_arch_pts = 10
        arch_pts = []
        for a in range(num_arch_pts):
            t = a / (num_arch_pts - 1)
            phi = t * (math.pi / 2)
            rad = 26.1 * math.cos(phi)
            hz = 0.5 + 22.1 * math.sin(phi)
            arch_pts.append((cx + rad * cos_r, cy + rad * sin_r, hz))
            
        for a in range(num_arch_pts - 1):
            p1 = arch_pts[a]
            p2 = arch_pts[a+1]
            add_cylinder_between_points(verts, faces, face_mats, 2, p1, p2, 0.6, steps=5)
            add_cylinder_between_points(verts, faces, face_mats, 3, 
                                        (p1[0] + cos_r*0.35, p1[1] + sin_r*0.35, p1[2]), 
                                        (p2[0] + cos_r*0.35, p2[1] + sin_r*0.35, p2[2]), 0.2, steps=3)

    # 4. Central Upgrade Core column inside dome
    v_core = len(verts)
    verts.append((cx, cy, 0.5))
    verts.append((cx, cy, 19.0))
    for s in range(12):
        ang = 2 * math.pi * s / 12
        verts.append((cx + 3.5 * math.cos(ang), cy + 3.5 * math.sin(ang), 0.5))
        verts.append((cx + 3.5 * math.cos(ang), cy + 3.5 * math.sin(ang), 19.0))
    for s in range(12):
        ns = (s + 1) % 12
        faces.append((v_core + 2 + 2*s, v_core + 2 + 2*ns, v_core + 3 + 2*ns, v_core + 3 + 2*s))
        face_mats.append(2)
        add_box(3.6 * math.cos(2*math.pi*s/12), 3.6 * math.sin(2*math.pi*s/12), 10.0, 0.2, 1.2, 3.6, 4)

    # Glowing vertical energy beam in main dome core (neon cyan)
    add_cylinder_between_points(verts, faces, face_mats, 3, (cx, cy, 0.5), (cx, cy, 18.0), 0.8, steps=5)
    for rz in [4.0, 9.0, 14.0]:
        v_loop = len(verts)
        for s in range(8):
            ang = s * 2 * math.pi / 8
            verts.append((cx + 2.0 * math.cos(ang), cy + 2.0 * math.sin(ang), rz))
        for s in range(8):
            p1 = verts[v_loop + s]
            p2 = verts[v_loop + (s+1)%8]
            add_cylinder_between_points(verts, faces, face_mats, 3, p1, p2, 0.1, steps=4)

    # 5. Hologram Displays on Front Plaza
    for bx in [-18.0, 18.0]:
        add_box(bx, -30.0, 2.7, 0.4, 0.4, 3.6, 2)
        add_box(bx, -30.0, 5.4, 4.8, 0.1, 2.4, 4)

    # 6. Entrance Portal on South side (at y = -26.0)
    add_box(0.0, -26.0, 3.5, 6.0, 0.6, 6.0, 2)
    add_box(0.0, -25.9, 3.5, 5.0, 0.1, 5.4, 1)
    add_box(0.0, -26.1, 6.75, 6.6, 0.8, 0.3, 3)

    # 7. Side wings (Wing A & B)
    for side, w_cx in [(-1.0, -38.0), (1.0, 38.0)]:
        w_cy = 210.0
        v_wdeck = len(verts)
        steps = 16
        verts.append((w_cx, w_cy, 0.5))
        verts.append((w_cx, w_cy, 0.0))
        for s in range(steps):
            ang = 2 * math.pi * s / steps
            verts.append((w_cx + 15.0 * math.cos(ang), w_cy + 15.0 * math.sin(ang), 0.5))
            verts.append((w_cx + 15.0 * math.cos(ang), w_cy + 15.0 * math.sin(ang), 0.0))
        for s in range(steps):
            ns = (s + 1) % steps
            faces.append((v_wdeck, v_wdeck + 2 + 2*s, v_wdeck + 2 + 2*ns))
            face_mats.append(0)
            faces.append((v_wdeck + 1, v_wdeck + 3 + 2*ns, v_wdeck + 3 + 2*s))
            face_mats.append(0)
            faces.append((v_wdeck + 2 + 2*s, v_wdeck + 3 + 2*s, v_wdeck + 3 + 2*ns, v_wdeck + 2 + 2*ns))
            face_mats.append(0)

        v_wdome = len(verts)
        wd_steps = 12
        wh_steps = 6
        for h in range(wh_steps + 1):
            h_frac = h / wh_steps
            phi = h_frac * (math.pi / 2)
            h_rad = 10.0 * math.cos(phi)
            h_z = 0.5 + 9.0 * math.sin(phi)
            for s in range(wd_steps):
                ang = 2 * math.pi * s / wd_steps
                verts.append((w_cx + h_rad * math.cos(ang), w_cy + h_rad * math.sin(ang), h_z))
        for h in range(wh_steps):
            for s in range(wd_steps):
                ns = (s + 1) % wd_steps
                v0 = v_wdome + h * wd_steps + s
                v1 = v_wdome + h * wd_steps + ns
                v2 = v_wdome + (h + 1) * wd_steps + ns
                v3 = v_wdome + (h + 1) * wd_steps + s
                faces.append((v0, v1, v2, v3))
                face_mats.append(1)

        # Inner reactor beam (neon cyan) inside bio-domes
        add_cylinder_between_points(verts, faces, face_mats, 3, (w_cx, w_cy, 0.5), (w_cx, w_cy, 8.5), 0.4, steps=4)
        v_wloop = len(verts)
        for s in range(6):
            ang = s * 2 * math.pi / 6
            verts.append((w_cx + 1.5 * math.cos(ang), w_cy + 1.5 * math.sin(ang), 4.5))
        for s in range(6):
            p1 = verts[v_wloop + s]
            p2 = verts[v_wloop + (s+1)%6]
            add_cylinder_between_points(verts, faces, face_mats, 3, p1, p2, 0.08, steps=3)

        for r_idx in range(4):
            r_ang = r_idx * 2 * math.pi / 4 + math.pi/4
            cos_r = math.cos(r_ang)
            sin_r = math.sin(r_ang)
            arch_pts = []
            for a in range(8):
                t = a / 7.0
                phi = t * (math.pi / 2)
                rad = 10.05 * math.cos(phi)
                hz = 0.5 + 9.05 * math.sin(phi)
                arch_pts.append((w_cx + rad * cos_r, w_cy + rad * sin_r, hz))
            for a in range(7):
                add_cylinder_between_points(verts, faces, face_mats, 2, arch_pts[a], arch_pts[a+1], 0.25, steps=4)
                add_cylinder_between_points(verts, faces, face_mats, 3, 
                                            (arch_pts[a][0] + cos_r*0.12, arch_pts[a][1] + sin_r*0.12, arch_pts[a][2]),
                                            (arch_pts[a+1][0] + cos_r*0.12, arch_pts[a+1][1] + sin_r*0.12, arch_pts[a+1][2]), 0.08, steps=3)

        num_ring_pts = 16
        ring_r = 4.0
        ring_z = 10.5
        v_ring = len(verts)
        for r_pt in range(num_ring_pts):
            r_ang = r_pt * 2 * math.pi / num_ring_pts
            verts.append((w_cx + ring_r * math.cos(r_ang), w_cy + ring_r * math.sin(r_ang), ring_z))
        for r_pt in range(num_ring_pts):
            p1 = verts[v_ring + r_pt]
            p2 = verts[v_ring + (r_pt + 1) % num_ring_pts]
            add_cylinder_between_points(verts, faces, face_mats, 3, p1, p2, 0.12, steps=4)

        for sp_ang in [0.0, math.pi, math.pi/2, -math.pi/2]:
            sp_x = w_cx + 12.5 * math.cos(sp_ang)
            sp_y = w_cy + 12.5 * math.sin(sp_ang)
            add_cylinder_between_points(verts, faces, face_mats, 2, (sp_x, sp_y, 0.5), (sp_x, sp_y, 1.8), 0.1, steps=4)
            add_box(sp_x - w_cx, sp_y - w_cy, 1.8, 3.0, 1.8, 0.08, 4)

    for side, w_cx in [(-1.0, -38.0), (1.0, 38.0)]:
        w_cy = 210.0
        corr_steps = 10
        corr_rad = 1.8
        for s in range(corr_steps):
            t = s / (corr_steps - 1)
            t_cor = 0.15 + t * 0.70
            curr_x = cx + t_cor * (w_cx - cx)
            curr_y = cy + t_cor * (w_cy - cy)
            curr_z = 2.0
            
            dc_x = w_cx - cx
            dc_y = w_cy - cy
            dc_len = math.hypot(dc_x, dc_y)
            n_x = -dc_y / dc_len if dc_len > 1e-3 else 0.0
            n_y = dc_x / dc_len if dc_len > 1e-3 else 1.0
            
            v_corr_ring = len(verts)
            for theta_idx in range(8):
                theta = theta_idx * 2 * math.pi / 8
                offset_x = corr_rad * math.cos(theta) * n_x
                offset_y = corr_rad * math.cos(theta) * n_y
                offset_z = corr_rad * math.sin(theta)
                verts.append((curr_x + offset_x, curr_y + offset_y, curr_z + offset_z))
                
            if s > 0:
                v_prev_ring = v_corr_ring - 8
                for theta_idx in range(8):
                    nt = (theta_idx + 1) % 8
                    faces.append((v_prev_ring + theta_idx, v_prev_ring + nt, v_corr_ring + nt, v_corr_ring + theta_idx))
                    face_mats.append(1)
                    
                    if s % 3 == 0:
                        add_cylinder_between_points(verts, faces, face_mats, 2, 
                                                    verts[v_corr_ring + theta_idx], 
                                                    verts[v_corr_ring + nt], 0.1, steps=3)

    # 8. Rooftop HVAC & Mechanical Utility Systems
    add_box(-24.0, 24.0, 1.25, 4.0, 3.0, 1.5, 0)
    add_box(-24.0, 24.0, 2.25, 3.0, 2.0, 0.5, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 24.0, cy + 24.0, 2.5), (cx - 24.0, cy + 24.0, 2.8), 0.6, steps=4)
    add_box(24.0, 24.0, 1.25, 2.5, 2.5, 1.5, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 22.0, cy + 24.0, 1.25), (cx - 15.0, cy + 20.0, 1.25), 0.15, steps=3)

    # 8b. Laboratory Phase 3 Realism Additions
    # 1) Three large HVAC cooling blocks on deck
    for hvac_x, hvac_y in [(-32.0, -18.0), (32.0, -18.0), (0.0, 32.0)]:
        add_box(hvac_x, hvac_y, 0.6, 2.2, 1.4, 0.2, 0)
        add_box(hvac_x, hvac_y, 1.3, 2.0, 1.2, 1.2, 2)
        add_box(hvac_x - 0.4, hvac_y, 1.92, 0.8, 0.8, 0.04, 0)
        add_box(hvac_x + 0.4, hvac_y, 1.92, 0.8, 0.8, 0.04, 0)
        dome_target_x = 25.8 * (hvac_x / math.hypot(hvac_x, hvac_y))
        dome_target_y = 25.8 * (hvac_y / math.hypot(hvac_x, hvac_y))
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx + hvac_x, cy + hvac_y, 1.0), (cx + dome_target_x, cy + dome_target_y, 1.0), 0.06, steps=4)

    # 2) 6 circular foundation air grilles/exhaust louvers
    for r_idx in range(6):
        ang = r_idx * 2 * math.pi / 6 + math.pi/12
        lx = 40.01 * math.cos(ang)
        ly = 40.01 * math.sin(ang)
        add_box(lx, ly, 0.25, 0.04, 2.4, 0.35, 2, rz=ang)
        add_box(lx, ly, 0.25, 0.02, 2.2, 0.28, 0, rz=ang)

    # 3) Caged metal maintenance access ladder at the back (x = 0, y = 26.2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.25, cy + 26.2, 0.5), (cx - 0.25, cy + 26.2, 12.0), 0.025, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 0.25, cy + 26.2, 0.5), (cx + 0.25, cy + 26.2, 12.0), 0.025, steps=4)
    for rz_step in range(8, 118, 3):
        hz = rz_step / 10.0
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.25, cy + 26.2, hz), (cx + 0.25, cy + 26.2, hz), 0.018, steps=3)
    for hz in [2.5, 4.0, 5.5, 7.0, 8.5, 10.0, 11.5]:
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.25, cy + 26.2, hz), (cx - 0.45, cy + 25.8, hz), 0.015, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.45, cy + 25.8, hz), (cx - 0.25, cy + 25.5, hz), 0.015, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.25, cy + 25.5, hz), (cx + 0.25, cy + 25.5, hz), 0.015, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 0.25, cy + 25.5, hz), (cx + 0.45, cy + 25.8, hz), 0.015, steps=3)
        add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 0.45, cy + 25.8, hz), (cx - 0.25, cy + 26.2, hz), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 0.45, cy + 25.8, 2.5), (cx - 0.45, cy + 25.8, 11.5), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx, cy + 25.5, 2.5), (cx, cy + 25.5, 11.5), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 0.45, cy + 25.8, 2.5), (cx + 0.45, cy + 25.8, 11.5), 0.015, steps=3)

    # Phase 12: Laboratory Security Entry Console Terminal
    # Terminal support post (index 2 - metal)
    add_box(3.6, -25.2, 1.0, 0.2, 0.2, 1.0, 2)
    # Sloped reader head (index 2 - metal)
    add_box(3.6, -25.3, 1.5, 0.35, 0.3, 0.12, 2)
    # Touchscreen display panel (index 3 - neon cyan)
    add_box(3.6, -25.35, 1.54, 0.28, 0.22, 0.02, 3)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)     # 0
    obj.data.materials.append(material_glass)        # 1
    obj.data.materials.append(material_metal)        # 2
    obj.data.materials.append(material_neon_cyan)    # 3
    obj.data.materials.append(material_light)        # 4
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_futuristic_shop(name, cx, cy, material_concrete, material_glass, material_metal, material_white_marble, material_gold, material_light, material_neon_cyan, material_wood, material_water):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((cx + bx + rx, cy + by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # 1. Raised square concrete base (50m x 50m)
    add_box(0.0, 0.0, 0.25, 50.0, 50.0, 0.5, 0)
    for dx, dy, lx, ly in [(0.0, -25.05, 50.2, 0.1), (0.0, 25.05, 50.2, 0.1),
                           (-25.05, 0.0, 0.1, 50.2), (25.05, 0.0, 0.1, 50.2)]:
        add_box(dx, dy, 0.1, lx, ly, 0.12, 4)

    add_box(-25.5, 0.0, 0.35, 1.2, 8.0, 0.3, 0)
    add_box(-26.3, 0.0, 0.18, 1.2, 8.0, 0.3, 0)

    # 2. Main Store Building (35m x 25m x 15m, centered at x = 7.5)
    add_box(25.0, 0.0, 7.75, 0.4, 25.0, 15.0, 3)
    add_box(7.5, 12.5, 7.75, 35.4, 0.4, 15.0, 3)
    add_box(7.5, -12.5, 7.75, 35.4, 0.4, 15.0, 3)
    
    for x in range(-5, 25, 5):
        add_box(x, 12.6, 7.75, 0.4, 0.05, 15.0, 4)
        add_box(x, -12.6, 7.75, 0.4, 0.05, 15.0, 4)
    for y in range(-10, 11, 4):
        add_box(25.1, y, 7.75, 0.05, 0.4, 15.0, 4)

    add_box(-10.0, 0.0, 7.75, 0.1, 24.6, 15.0, 1)
    for y in [-12.2, -6.0, 0.0, 6.0, 12.2]:
        add_box(-10.05, y, 7.75, 0.3, 0.3, 15.0, 4)

    add_box(-12.8, 0.0, 9.7, 6.0, 10.0, 0.2, 4)
    add_box(-15.5, -4.9, 4.85, 0.2, 0.2, 9.7, 2)
    add_box(-15.5, 4.9, 4.85, 0.2, 0.2, 9.7, 2)
    add_box(-10.0, 0.0, 4.0, 0.05, 4.8, 8.0, 1)

    # 3. Logo Signage Tower (Height 20m)
    add_box(-18.0, 12.5, 10.25, 1.2, 1.2, 20.0, 4)
    add_box(-18.0, 11.85, 18.0, 0.2, 1.6, 1.6, 5)

    # 4. Showcase window pedestal
    add_box(-12.0, 6.0, 1.5, 1.6, 1.6, 1.6, 4)
    for r_ang in range(12):
        ang = r_ang * 2 * math.pi / 12
        rx = -12.0 + 1.0 * math.cos(ang)
        ry = 6.0
        rz = 2.8 + 1.0 * math.sin(ang)
        add_box(rx, ry, rz, 0.16, 0.16, 0.16, 5)

    # 5. Outside Landscaping
    add_box(-18.0, -14.0, 0.6, 3.0, 12.0, 0.7, 0)
    add_box(-18.0, -14.0, 1.0, 2.6, 11.6, 0.1, 3)
    
    add_box(-18.0, 18.0, 0.7, 1.6, 6.0, 0.1, 2)
    add_box(-18.4, 15.8, 0.45, 0.4, 0.4, 0.45, 4)
    add_box(-18.4, 20.2, 0.45, 0.4, 0.4, 0.45, 4)

    # 6. Rooftop Lounge Deck (z_floor = 15.5)
    add_box(7.5, 0.0, 15.55, 34.6, 24.6, 0.1, 7)
    
    # Glass safety railing
    add_box(7.5, 12.3, 16.1, 34.6, 0.08, 1.1, 1)
    add_box(7.5, -12.3, 16.1, 34.6, 0.08, 1.1, 1)
    add_box(24.7, 0.0, 16.1, 0.08, 24.6, 1.1, 1)
    add_box(-9.9, -3.0, 16.1, 0.08, 18.6, 1.1, 1)
    
    # Railing gold posts
    for rx in range(-9, 25, 4):
        add_cylinder_between_points(verts, faces, face_mats, 4, (rx, 12.3, 15.5), (rx, 12.3, 16.65), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 4, (rx, -12.3, 15.5), (rx, -12.3, 16.65), 0.05, steps=4)
    for ry in range(-12, 13, 4):
        add_cylinder_between_points(verts, faces, face_mats, 4, (24.7, ry, 15.5), (24.7, ry, 16.65), 0.05, steps=4)

    # 7. Rooftop Solar Pergola
    col_x = [0.0, 16.0]
    col_y = [-8.0, 8.0]
    for px in col_x:
        for py in col_y:
            add_cylinder_between_points(verts, faces, face_mats, 4, (px, py, 15.6), (px, py, 19.2), 0.12, steps=4)
    add_box(8.0, -8.0, 19.25, 16.4, 0.3, 0.15, 4)
    add_box(8.0, 8.0, 19.25, 16.4, 0.3, 0.15, 4)
    add_box(0.0, 0.0, 19.25, 0.3, 16.3, 0.15, 4)
    add_box(16.0, 0.0, 19.25, 0.3, 16.3, 0.15, 4)
    for sx in range(2, 15, 4):
        add_box(sx, 0.0, 19.4, 3.2, 15.6, 0.06, 2)
        add_box(sx, 0.0, 19.45, 3.0, 15.2, 0.02, 5)

    # 8. Spiral Staircase (North-West side)
    stair_cx = -12.5
    stair_cy = 13.0
    add_cylinder_between_points(verts, faces, face_mats, 2, (stair_cx, stair_cy, 0.5), (stair_cx, stair_cy, 15.5), 0.16, steps=6)
    num_steps = 32
    step_h = 15.0 / num_steps
    for s in range(num_steps):
        h_s = 0.5 + s * step_h
        ang_s = s * (3 * math.pi / 2) / num_steps
        cos_s = math.cos(ang_s)
        sin_s = math.sin(ang_s)
        
        v_step = len(verts)
        w_len = 1.6
        w_w = 0.35
        nx_s = -sin_s
        ny_s = cos_s
        
        verts.append((stair_cx, stair_cy, h_s))
        verts.append((stair_cx + w_len * cos_s - w_w/2 * nx_s, stair_cy + w_len * sin_s - w_w/2 * ny_s, h_s))
        verts.append((stair_cx + w_len * cos_s + w_w/2 * nx_s, stair_cy + w_len * sin_s + w_w/2 * ny_s, h_s))
        verts.append((stair_cx, stair_cy, h_s + 0.08))
        verts.append((stair_cx + w_len * cos_s - w_w/2 * nx_s, stair_cy + w_len * sin_s - w_w/2 * ny_s, h_s + 0.08))
        verts.append((stair_cx + w_len * cos_s + w_w/2 * nx_s, stair_cy + w_len * sin_s + w_w/2 * ny_s, h_s + 0.08))
        
        faces.append((v_step + 0, v_step + 1, v_step + 2))
        faces.append((v_step + 3, v_step + 5, v_step + 4))
        faces.append((v_step + 0, v_step + 3, v_step + 4, v_step + 1))
        faces.append((v_step + 1, v_step + 4, v_step + 5, v_step + 2))
        faces.append((v_step + 2, v_step + 5, v_step + 3, v_step + 0))
        for _ in range(5): face_mats.append(7)
        
    add_box(stair_cx, stair_cy, 17.0, 3.6, 3.6, 3.0, 1)
    add_box(stair_cx, stair_cy, 18.6, 3.8, 3.8, 0.2, 2)
    for dx in [-1.8, 1.8]:
        for dy in [-1.8, 1.8]:
            add_box(stair_cx + dx, stair_cy + dy, 17.0, 0.15, 0.15, 3.0, 2)

    # 9. Interior Showroom Display
    add_box(23.5, 0.0, 1.25, 0.8, 18.0, 1.5, 3)
    add_box(23.5, -6.0, 2.5, 0.6, 3.2, 0.1, 6)
    add_box(23.5, 0.0, 2.5, 0.6, 3.2, 0.1, 6)
    add_box(23.5, 6.0, 2.5, 0.6, 3.2, 0.1, 6)
    for sh_y in [-6.0, 0.0, 6.0]:
        add_box(23.5, sh_y, 2.4, 0.6, 2.8, 0.06, 1)
        add_box(23.4, sh_y, 2.65, 0.35, 0.18, 0.2, 4)

    for sy in [-4.0, 4.0]:
        add_box(5.0, sy, 0.4, 1.2, 1.2, 0.8, 4)
        add_box(5.0, sy, 0.82, 1.4, 1.4, 0.05, 3)
        add_box(5.0, sy, 0.95, 0.4, 0.2, 0.2, 5)
        add_box(5.0, sy, 1.3, 0.8, 0.8, 0.9, 1)

    for sy in [-8.0, 8.0]:
        add_cylinder_between_points(verts, faces, face_mats, 2, (15.0, sy - 1.5, 0.5), (15.0, sy - 1.5, 2.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 2, (15.0, sy + 1.5, 0.5), (15.0, sy + 1.5, 2.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 2, (15.0, sy - 1.5, 2.1), (15.0, sy + 1.5, 2.1), 0.03, steps=4)
        for offset in [-1.0, -0.5, 0.0, 0.5, 1.0]:
            add_box(15.0, sy + offset, 1.3, 0.1, 0.4, 1.2, 7)

    add_box(-2.0, 0.0, 0.6, 1.6, 4.0, 1.2, 3)
    add_box(-2.0, 0.0, 1.4, 0.1, 0.6, 0.4, 6)
    add_box(-2.0, -0.8, 1.25, 0.4, 0.4, 0.1, 4)

    # 10. Front Entrance Stepping Stone reflecting pool
    pool_cx = -18.0
    pool_cy = 0.0
    add_box(pool_cx, pool_cy, 0.1, 12.0, 18.0, 0.2, 0)
    add_box(pool_cx, pool_cy, 0.15, 11.6, 17.6, 0.02, 8)
    for sx in range(-23, -11, 3):
        add_box(sx, 0.0, 0.2, 2.0, 2.0, 0.1, 3)
        
    # 11. Rooftop Lounge Furniture & HVAC Systems
    add_box(12.0, 0.0, 15.9, 2.0, 2.0, 0.6, 3)
    for sx, sy, srz in [(12.0, -2.2, 0.0), (12.0, 2.2, math.pi), (9.8, 0.0, -math.pi/2), (14.2, 0.0, math.pi/2)]:
        add_box(sx, sy, 15.75, 1.6, 0.8, 0.4, 7, rz=srz)
        add_box(sx, sy, 16.05, 1.5, 0.7, 0.2, 0, rz=srz)
        
    # L-shaped sky lounge couch
    add_box(18.0, 6.0, 15.8, 5.0, 1.0, 0.6, 7)
    add_box(18.0, 6.0, 16.2, 4.8, 0.8, 0.2, 3)
    add_box(20.0, 8.0, 15.8, 1.0, 4.0, 0.6, 7)
    add_box(20.0, 8.0, 16.2, 0.8, 3.8, 0.2, 3)
    add_box(20.0, 6.0, 15.7, 1.6, 1.0, 0.3, 7)
    # Solar parasol
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 20.0, cy + 6.0, 15.5), (cx + 20.0, cy + 6.0, 18.2), 0.06, steps=4)
    add_box(20.0, 6.0, 18.25, 3.2, 3.2, 0.08, 3)
    
    # Rooftop HVAC system
    add_box(22.0, -8.0, 16.15, 3.0, 2.0, 1.2, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 22.0, cy - 8.0, 16.75), (cx + 22.0, cy - 8.0, 17.0), 0.45, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 20.5, cy - 8.0, 15.7), (cx + 21.5, cy - 8.0, 15.7), 0.1, steps=3)
    
    # Phase 3 Shop Realism Upgrades: access hatch and cooling unit details
    add_box(4.0, -6.0, 15.65, 1.3, 1.3, 0.15, 2)
    add_box(4.0, -6.0, 15.75, 1.1, 1.1, 0.05, 0)
    add_box(4.4, -6.0, 15.8, 0.04, 0.3, 0.04, 4)
    add_box(22.0, -8.0, 16.8, 1.0, 1.0, 0.1, 0)
    add_box(20.3, -8.0, 16.1, 0.2, 0.4, 0.8, 4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx + 23.0, cy - 8.0, 16.2), (cx + 23.0, cy - 8.0, 15.6), 0.08, steps=3)
    
    # 12. Double Glass-Wall Waterfalls on West Facade
    add_box(-10.15, -6.0, 7.8, 0.1, 5.0, 15.0, 8)
    add_box(-10.15, 6.0, 7.8, 0.1, 5.0, 15.0, 8)

    # 13. Flagship Store Fire Escape Ladder (Phase 5)
    ladder_rel_x = 25.2 # just outside the east wall (x = 25.0)
    ladder_rel_y = 8.0
    
    # 2 vertical rails (index 2 - metal)
    add_box(ladder_rel_x, 7.7, 7.75, 0.03, 0.03, 14.5, 2)
    add_box(ladder_rel_x, 8.3, 7.75, 0.03, 0.03, 14.5, 2)
    
    # Horizontal rungs every 0.3m from z = 0.5 to 15.0
    for rung_z in [0.5 + idx * 0.3 for idx in range(49)]:
        add_box(ladder_rel_x, ladder_rel_y, rung_z, 0.02, 0.6, 0.02, 2)
        
    # Wall brackets at z = 3.0, 6.0, 9.0, 12.0
    for b_z in [3.0, 6.0, 9.0, 12.0]:
        add_box(25.1, 7.7, b_z, 0.2, 0.03, 0.03, 2)
        add_box(25.1, 8.3, b_z, 0.2, 0.03, 0.03, 2)
        
    # Safety cage hoops from z = 2.5 to 15.0 every 2.5m (6 hoops)
    for hoop_z in [2.5, 5.0, 7.5, 10.0, 12.5, 15.0]:
        add_box(25.6, ladder_rel_y, hoop_z, 0.02, 0.8, 0.04, 2)
        add_box(25.4, 7.6, hoop_z, 0.4, 0.02, 0.04, 2)
        add_box(25.4, 8.4, hoop_z, 0.4, 0.02, 0.04, 2)
        
    # 3 vertical straps running from z = 2.5 to 15.0
    add_box(25.6, 8.0, 8.75, 0.02, 0.04, 12.5, 2)
    add_box(25.4, 7.6, 8.75, 0.04, 0.02, 12.5, 2)
    add_box(25.4, 8.4, 8.75, 0.04, 0.02, 12.5, 2)

    # Phase 12: Flagship Store Electronic Promotional Signboards
    for sign_y in [-3.2, 3.2]:
        # Metal stand base (index 2)
        add_box(-13.0, sign_y, 0.4, 0.1, 0.6, 0.8, 2)
        # Gold cabinet frame (index 4)
        add_box(-13.0, sign_y, 1.3, 0.12, 0.8, 1.0, 4)
        # Neon cyan screen (index 6)
        add_box(-12.93, sign_y, 1.3, 0.02, 0.72, 0.92, 6)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_concrete)     # 0
    obj.data.materials.append(material_glass)        # 1
    obj.data.materials.append(material_metal)        # 2
    obj.data.materials.append(material_white_marble) # 3
    obj.data.materials.append(material_gold)         # 4
    obj.data.materials.append(material_light)        # 5
    obj.data.materials.append(material_neon_cyan)    # 6
    obj.data.materials.append(material_wood)         # 7
    obj.data.materials.append(material_water)        # 8
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj



def create_river_embankments(name, material_concrete, material_stone, material_wood, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    sub_steps = 12
    width = 18.0
    
    for i in range(len(RIVER_POINTS) - 1):
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        
        for s in range(sub_steps):
            t1 = s / sub_steps
            t2 = (s + 1) / sub_steps
            
            def get_river_pt(t):
                x = x1 + t * (x2 - x1)
                y = y1 + t * (y2 - y1)
                z_seg1 = RIVER_Z[i]
                z_seg2 = RIVER_Z[i+1]
                water_z = z_seg1 + t * (z_seg2 - z_seg1)
                return x, y, water_z
                
            rx1, ry1, rz1 = get_river_pt(t1)
            rx2, ry2, rz2 = get_river_pt(t2)
            
            dx = rx2 - rx1
            dy = ry2 - ry1
            length = math.hypot(dx, dy)
            ux, uy = -dy/length if length > 1e-3 else 0.0, dx/length if length > 1e-3 else 1.0
            
            mx, my = (rx1 + rx2)/2, (ry1 + ry2)/2
            mz = (rz1 + rz2)/2
            ang = math.atan2(dy, dx)
            
            # Left bank curb
            lx, ly = mx - ux * 9.2, my - uy * 9.2
            add_box(lx, ly, mz + 0.15, length + 0.1, 0.4, 0.4, 1, rz=ang)
            # Right bank curb
            rx, ry = mx + ux * 9.2, my + uy * 9.2
            add_box(rx, ry, mz + 0.15, length + 0.1, 0.4, 0.4, 1, rz=ang)
            
            # Stormwater outfalls at specific segments along the river (Phase 3)
            if i in [12, 28, 44] and s == 0:
                lx_o, ly_o = mx - ux * 9.2, my - uy * 9.2
                add_box(lx_o, ly_o, mz + 0.15, 0.6, 0.6, 0.6, 0, rz=ang)
                add_cylinder_between_points(verts, faces, face_mats, 3, (lx_o, ly_o, mz - 0.1), (lx_o - ux * 0.8, ly_o - uy * 0.8, mz - 0.1), 0.22, steps=4)
                add_box(lx_o - ux * 0.05, ly_o - uy * 0.05, mz - 0.1, 0.36, 0.36, 0.36, 0, rz=ang)
            
            # Waterlilies & Reeds organic micro-details
            if (i * sub_steps + s) % 15 == 0:
                # Lily pad (green - index 6)
                add_box(mx - ux * 8.2, my - uy * 8.2, mz, 0.6, 0.6, 0.02, 6, rz=ang + 0.2)
                # Lily flower (light - index 7)
                add_box(mx - ux * 8.2, my - uy * 8.2, mz + 0.02, 0.12, 0.12, 0.08, 7)
                # Reed 1 stalk (green - index 6)
                add_cylinder_between_points(verts, faces, face_mats, 6, (mx + ux * 8.8, my + uy * 8.8, mz - 0.2), (mx + ux * 8.7, my + uy * 8.7, mz + 0.8), 0.03, steps=3)
                # Reed 1 cattail tip (brown/wood - index 2)
                add_cylinder_between_points(verts, faces, face_mats, 2, (mx + ux * 8.7, my + uy * 8.7, mz + 0.65), (mx + ux * 8.7, my + uy * 8.7, mz + 0.8), 0.05, steps=3)
                # Reed 2 stalk (green - index 6)
                add_cylinder_between_points(verts, faces, face_mats, 6, (mx + ux * 8.9, my + uy * 8.9, mz - 0.2), (mx + ux * 8.8, my + uy * 8.8, mz + 0.6), 0.02, steps=3)
            
            # Cantilevered wooden viewing docks at segments 2 and 7
            if i in [2, 7] and s == 6:
                side_dir = -1.0 if i == 2 else 1.0
                dock_x = mx + side_dir * ux * 10.8
                dock_y = my + side_dir * uy * 10.8
                add_box(dock_x, dock_y, mz + 0.35, 4.0, 4.0, 0.1, 2, rz=ang)
                for dx_p in [-1.8, 1.8]:
                    for dy_p in [-1.8, 1.8]:
                        px = dock_x + dx_p * math.cos(ang) - dy_p * math.sin(ang)
                        py = dock_y + dx_p * math.sin(ang) + dy_p * math.cos(ang)
                        add_cylinder_between_points(verts, faces, face_mats, 2, (px, py, mz - 1.2), (px, py, mz + 0.3), 0.12, steps=4)
                for side_r in [-1.95, 1.95]:
                    rx_r = dock_x + side_r * math.cos(ang)
                    ry_r = dock_y + side_r * math.sin(ang)
                    add_box(rx_r, ry_r, mz + 0.85, 0.1, 4.0, 1.0, 3, rz=ang)
                    
            # Floating wooden duck house at segment 4, s = 6 (wood index 2)
            if i == 4 and s == 6:
                # Raft base
                add_box(mx, my, mz + 0.04, 1.2, 1.2, 0.08, 2, rz=ang)
                # Walls
                add_box(mx - 0.45 * math.cos(ang), my - 0.45 * math.sin(ang), mz + 0.48, 0.1, 0.8, 0.8, 2, rz=ang)
                add_box(mx - 0.45 * math.sin(ang), my + 0.45 * math.cos(ang), mz + 0.48, 0.8, 0.1, 0.8, 2, rz=ang)
                add_box(mx + 0.45 * math.sin(ang), my - 0.45 * math.cos(ang), mz + 0.48, 0.8, 0.1, 0.8, 2, rz=ang)
                # Front entry posts and lintel
                add_box(mx + 0.45 * math.cos(ang) - 0.3 * math.sin(ang), my + 0.45 * math.sin(ang) + 0.3 * math.cos(ang), mz + 0.38, 0.1, 0.2, 0.6, 2, rz=ang)
                add_box(mx + 0.45 * math.cos(ang) + 0.3 * math.sin(ang), my + 0.45 * math.sin(ang) - 0.3 * math.cos(ang), mz + 0.38, 0.1, 0.2, 0.6, 2, rz=ang)
                add_box(mx + 0.45 * math.cos(ang), my + 0.45 * math.sin(ang), mz + 0.78, 0.1, 0.8, 0.2, 2, rz=ang)
                # Stepped gabled roof layers
                add_box(mx, my, mz + 0.9, 1.0, 1.1, 0.06, 2, rz=ang)
                add_box(mx, my, mz + 0.96, 0.8, 1.1, 0.06, 2, rz=ang)
                add_box(mx, my, mz + 1.02, 0.5, 1.1, 0.06, 2, rz=ang)
                add_box(mx, my, mz + 1.08, 0.2, 1.1, 0.06, 2, rz=ang)
                
            # Phase 9: Riverbank Safety Lifebuoy Stands
            # Stand 1 (Left Bank at segment 12)
            if i == 12 and s == 4:
                px, py = mx - ux * 9.3, my - uy * 9.3
                # Post (index 5 - white)
                add_cylinder_between_points(verts, faces, face_mats, 5, (px, py, mz + 0.15), (px, py, mz + 1.45), 0.03, steps=4)
                # Lifebuoy orange ring parts (index 4 - orange)
                add_box(px - ux * 0.12, py - uy * 0.12, mz + 1.1, 0.14, 0.14, 0.35, 4, rz=ang)
                add_box(px - ux * 0.12, py - uy * 0.12, mz + 1.25, 0.35, 0.14, 0.14, 4, rz=ang)
                
            # Stand 2 (Right Bank at segment 35)
            if i == 35 and s == 8:
                px, py = mx + ux * 9.3, my + uy * 9.3
                # Post (index 5 - white)
                add_cylinder_between_points(verts, faces, face_mats, 5, (px, py, mz + 0.15), (px, py, mz + 1.45), 0.03, steps=4)
                # Lifebuoy orange ring parts (index 4 - orange)
                add_box(px + ux * 0.12, py + uy * 0.12, mz + 1.1, 0.14, 0.14, 0.35, 4, rz=ang)
                add_box(px + ux * 0.12, py + uy * 0.12, mz + 1.25, 0.35, 0.14, 0.14, 4, rz=ang)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_stone)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    
    mat_orange = bpy.data.materials.get("Stadium_Orange")
    if mat_orange:
        obj.data.materials.append(mat_orange) # 4
    else:
        obj.data.materials.append(material_metal)
        
    mat_white = bpy.data.materials.get("Stadium_Seat_White")
    if mat_white:
        obj.data.materials.append(mat_white) # 5
    else:
        obj.data.materials.append(material_concrete)
        
    mat_greenery = bpy.data.materials.get("Stadium_Greenery")
    if mat_greenery:
        obj.data.materials.append(mat_greenery) # 6
    else:
        obj.data.materials.append(material_concrete)
        
    mat_light = bpy.data.materials.get("Stadium_Light")
    if mat_light:
        obj.data.materials.append(mat_light) # 7
    else:
        obj.data.materials.append(material_concrete)

    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_monorail_interior_and_depot(name, material_concrete, material_metal, material_glass, material_light, material_wood, material_orange):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    st_x = 70.0
    st_y = -121.24
    plat_y = st_y - 2.6
    rz = 6.0
    
    for tx in [st_x - 3.0, st_x - 1.5, st_x, st_x + 1.5]:
        add_box(tx, plat_y - 1.2, rz + 0.45, 0.3, 1.0, 0.9, 1)
        add_box(tx, plat_y - 1.2, rz + 0.6, 0.4, 0.05, 0.5, 2)
        add_box(tx, plat_y - 0.75, rz + 0.92, 0.15, 0.15, 0.02, 3)
        # Card reader tap panel & LED entry indicators
        add_box(tx, plat_y - 0.9, rz + 0.91, 0.1, 0.1, 0.04, 0)
        add_box(tx, plat_y - 0.75, rz + 0.92, 0.02, 0.08, 0.01, 3)
        
    # Phase 7: Acrylic glass gate wings between turnstile pillars
    for lane_idx, l_x in enumerate([st_x - 2.25, st_x - 0.75, st_x + 0.75]):
        add_box(l_x - 0.25, plat_y - 1.2, rz + 0.6, 0.22, 0.03, 0.6, 2)
        add_box(l_x + 0.25, plat_y - 1.2, rz + 0.6, 0.22, 0.03, 0.6, 2)
        indicator_mat = 6 if lane_idx == 2 else 3
        add_box(l_x - 0.25, plat_y - 1.2, rz + 0.91, 0.05, 0.05, 0.02, indicator_mat)
        add_box(l_x + 0.25, plat_y - 1.2, rz + 0.91, 0.05, 0.05, 0.02, indicator_mat)
        
    for tx in [st_x - 7.0, st_x + 7.0]:
        add_box(tx, plat_y - 1.6, rz + 0.9, 0.8, 0.6, 1.8, 0)
        add_box(tx, plat_y - 1.28, rz + 1.2, 0.6, 0.05, 0.8, 2)
        add_box(tx, plat_y - 1.28, rz + 0.6, 0.4, 0.1, 0.1, 1)
        
    for s in range(16):
        ang = s / 15.0
        cx = -60.0 - s * 2.5
        cy = -121.24 - 15.0 * math.sin(ang * math.pi / 2)
        cz = 6.0
        if s % 4 == 0:
            cz_base = get_terrain_height(cx, cy)
            col_h = cz - 0.4 - cz_base
            if col_h > 0:
                add_box(cx, cy, cz_base + col_h/2, 0.8, 0.8, col_h, 0)
        add_box(cx, cy, cz, 2.7, 0.5, 0.6, 0)
        add_box(cx, cy, cz + 0.35, 2.7, 0.15, 0.1, 1)
        
        # Conductor rail along the side of the depot track
        if s < 15:
            ang_next = (s + 1) / 15.0
            cx_next = -60.0 - (s + 1) * 2.5
            cy_next = -121.24 - 15.0 * math.sin(ang_next * math.pi / 2)
            dx_d = cx_next - cx
            dy_d = cy_next - cy
            seg_len_d = math.hypot(dx_d, dy_d) + 0.05
            seg_ang_d = math.atan2(dy_d, dx_d)
            nx_d = -dy_d / seg_len_d
            ny_d = dx_d / seg_len_d
            cond_x = cx + nx_d * 0.22
            cond_y = cy + ny_d * 0.22
            add_box(cond_x, cond_y, cz - 0.15, seg_len_d, 0.05, 0.05, 1, rz=seg_ang_d)
            if s % 3 == 0:
                br_x = cx + nx_d * 0.11
                br_y = cy + ny_d * 0.11
                add_box(br_x, br_y, cz - 0.15, 0.22, 0.08, 0.06, 1, rz=seg_ang_d)
        
        # Phase 13: Depot Track expansion joint wrappers
        if s % 4 == 0:
            add_box(cx - 1.35, cy, cz, 0.08, 0.54, 0.64, 1)
        
        # Parked maintenance handcar speeder trolley at segment 8
        if s == 8:
            # Wooden platform (material index 4)
            add_box(cx, cy, cz + 0.42, 1.8, 0.7, 0.06, 4)
            # Axles & wheels (material index 1 - metal)
            add_box(cx - 0.6, cy, cz + 0.36, 0.08, 0.76, 0.08, 1)
            add_box(cx + 0.6, cy, cz + 0.36, 0.08, 0.76, 0.08, 1)
            add_box(cx - 0.6, cy - 0.28, cz + 0.30, 0.2, 0.08, 0.2, 1)
            add_box(cx - 0.6, cy + 0.28, cz + 0.30, 0.2, 0.08, 0.2, 1)
            add_box(cx + 0.6, cy - 0.28, cz + 0.30, 0.2, 0.08, 0.2, 1)
            add_box(cx + 0.6, cy + 0.28, cz + 0.30, 0.2, 0.08, 0.2, 1)
            # Pump handle lever post (metal)
            add_box(cx, cy, cz + 0.65, 0.06, 0.06, 0.4, 1)
            add_box(cx, cy, cz + 0.85, 0.6, 0.04, 0.04, 1)
            # Wood handles
            add_box(cx - 0.3, cy, cz + 0.85, 0.04, 0.3, 0.04, 4)
            add_box(cx + 0.3, cy, cz + 0.85, 0.04, 0.3, 0.04, 4)
            # Orange toolbox (material index 5)
            add_box(cx - 0.5, cy + 0.20, cz + 0.55, 0.25, 0.4, 0.2, 5)
            add_box(cx - 0.5, cy + 0.20, cz + 0.66, 0.04, 0.3, 0.03, 1) # toolbox handle
            # Metal tool tray
            add_box(cx - 0.5, cy - 0.20, cz + 0.48, 0.15, 0.2, 0.08, 1)
            
            # Phase 8: Monorail Depot Maintenance Access Platform & Safety Ladder
            plat_x, plat_y = cx, cy - 0.95
            plat_z = cz + 0.35
            cz_base = get_terrain_height(plat_x, plat_y)
            
            # 1. Metal access platform deck (index 1 - metal)
            add_box(plat_x, plat_y, plat_z, 2.0, 0.8, 0.06, 1)
            # 2. Four vertical support pillars from ground to platform (index 1)
            for dx in [-0.9, 0.9]:
                for dy in [-0.3, 0.3]:
                    col_h = plat_z - 0.03 - cz_base
                    add_box(plat_x + dx, plat_y + dy, cz_base + col_h/2, 0.08, 0.08, col_h, 1)
            # 3. Platform safety railings (index 1)
            add_box(plat_x, plat_y - 0.38, plat_z + 0.45, 2.0, 0.03, 0.9, 1)
            add_box(plat_x + 0.98, plat_y, plat_z + 0.45, 0.03, 0.8, 0.9, 1)
            add_box(plat_x - 0.98, plat_y + 0.2, plat_z + 0.45, 0.03, 0.4, 0.9, 1)
            
            # 4. Vertical Maintenance Ladder (index 1)
            lad_x = plat_x - 0.95
            lad_y = plat_y - 0.2
            add_cylinder_between_points(verts, faces, face_mats, 1, (lad_x, lad_y, cz_base), (lad_x, lad_y, plat_z + 1.0), 0.03, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 1, (lad_x, lad_y + 0.4, cz_base), (lad_x, lad_y + 0.4, plat_z + 1.0), 0.03, steps=4)
            num_rungs = int((plat_z + 0.9 - cz_base) / 0.35)
            for r_idx in range(num_rungs):
                rz_rung = cz_base + r_idx * 0.35 + 0.2
                add_cylinder_between_points(verts, faces, face_mats, 1, (lad_x, lad_y, rz_rung), (lad_x, lad_y + 0.4, rz_rung), 0.015, steps=3)
        
    # Phase 11: Monorail Maintenance Tool Shed
    shed_x, shed_y = -90.0, -125.0
    shed_z = get_terrain_height(shed_x, shed_y)
    # Concrete foundation (index 0)
    add_box(shed_x, shed_y, shed_z + 0.05, 2.4, 1.8, 0.1, 0)
    # Corrugated metal walls (index 1)
    add_box(shed_x, shed_y, shed_z + 1.05, 2.2, 1.6, 2.0, 1)
    # Sloping roof plate (index 1)
    add_box(shed_x, shed_y, shed_z + 2.08, 2.4, 1.8, 0.08, 1, rz=math.radians(5))
    # Sliding door panel - half open (index 4 - wood/metal look)
    add_box(shed_x + 1.08, shed_y + 0.2, shed_z + 0.95, 0.04, 0.7, 1.7, 4)
    # Ventilation louvers on back wall (index 1)
    add_box(shed_x - 1.08, shed_y, shed_z + 1.6, 0.04, 0.4, 0.3, 1)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_orange)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_cafe_and_streetlamps(name, material_concrete, material_wood, material_metal, material_light, material_neon_cyan):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = 162.0, -14.0
    add_box(cx, cy, 0.7, 4.0, 1.2, 0.9, 0)
    add_box(cx, cy, 1.18, 4.2, 1.4, 0.06, 1)
    
    # Espresso Machine & Coffee Cups
    add_box(cx - 1.2, cy, 1.45, 0.7, 0.5, 0.5, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (cx - 1.2, cy - 0.2, 1.2), (cx - 1.2, cy - 0.2, 1.4), 0.03, steps=3)
    for cup_x in [cx + 0.4, cx + 0.8, cx + 1.2]:
        add_box(cup_x, cy - 0.2, 1.28, 0.15, 0.15, 0.12, 0)
        add_box(cup_x + 0.08, cy - 0.2, 1.28, 0.04, 0.04, 0.08, 2) # cup handle
    
    for sx in [cx - 1.2, cx - 0.4, cx + 0.4, cx + 1.2]:
        add_cylinder_between_points(verts, faces, face_mats, 2, (sx, cy - 1.2, 0.25), (sx, cy - 1.2, 0.8), 0.05, steps=4)
        add_box(sx, cy - 1.2, 0.82, 0.4, 0.4, 0.05, 1)
        
    add_box(cx, cy + 0.55, 1.8, 2.0, 0.1, 1.2, 2)
    add_box(cx, cy + 0.52, 1.8, 1.8, 0.02, 1.0, 4)
    
    lamp_positions = [
        (-60.0, 110.0), (60.0, 110.0), (-120.0, -100.0), (120.0, -100.0),
        (-140.0, 140.0), (140.0, 140.0), (-140.0, -140.0), (140.0, -140.0),
        (0.0, 160.0), (0.0, -160.0), (110.0, 0.0), (-110.0, 0.0),
        (0.0, 260.0), (0.0, -260.0), (220.0, 0.0), (-220.0, 0.0)
    ]
    
    for l_idx, (lx, ly) in enumerate(lamp_positions):
        lz = get_terrain_height(lx, ly)
        add_box(lx, ly, lz + 0.2, 0.4, 0.4, 0.4, 0)
        # Utility access hatch door
        add_box(lx, ly + 0.2, lz + 0.6, 0.15, 0.02, 0.3, 2)
        add_cylinder_between_points(verts, faces, face_mats, 2, (lx, ly, lz + 0.4), (lx, ly, lz + 4.8), 0.08, steps=4)
        add_box(lx, ly, lz + 4.85, 0.8, 0.8, 0.04, 2, rz=math.pi/4)
        # Glowing Solar Grid details
        add_box(lx, ly, lz + 4.88, 0.7, 0.7, 0.01, 4, rz=math.pi/4)
        add_box(lx, ly - 0.4, lz + 4.5, 0.3, 0.3, 0.15, 3)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_neon_cyan)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_holograms_and_utilities(name, material_metal, material_glass, material_neon_cyan, material_concrete):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    holo_positions = [
        (-40.0, -135.0, 0.4),
        (135.0, 40.0, 0.8),
        (-135.0, -40.0, 0.2),
        (40.0, 135.0, 0.6)
    ]
    
    for h_idx, (hx, hy, h_ang) in enumerate(holo_positions):
        hz = get_terrain_height(hx, hy)
        add_box(hx, hy, hz + 0.3, 0.3, 0.3, 0.6, 0)
        add_cylinder_between_points(verts, faces, face_mats, 0, (hx, hy, hz + 0.6), (hx, hy, hz + 3.2), 0.1, steps=4)
        add_box(hx, hy, hz + 3.2, 3.2, 0.1, 2.0, 1, rz=h_ang)
        add_box(hx, hy, hz + 3.2, 3.0, 0.02, 1.8, 2, rz=h_ang)
        
    utility_positions = [
        (-42.0, -133.0), (133.0, 42.0), (-133.0, -42.0), (42.0, 133.0),
        (2.0, 162.0), (2.0, -162.0), (112.0, 2.0), (-112.0, 2.0)
    ]
    
    for ux, uy in utility_positions:
        uz = get_terrain_height(ux, uy)
        add_box(ux, uy, uz + 0.45, 0.45, 0.45, 0.9, 0)
        add_box(ux, uy, uz + 0.92, 0.47, 0.47, 0.04, 2)
        # Glowing recycling icon panel on the front face
        add_box(ux, uy - 0.23, uz + 0.5, 0.2, 0.02, 0.2, 2)
        
        add_box(ux + 0.8, uy + 0.8, uz + 0.5, 0.5, 0.5, 1.0, 3)
        add_box(ux + 0.8, uy + 0.8, uz + 1.02, 0.1, 0.1, 0.06, 0)
        # Slotted metallic drain grate inside the fountain basin
        add_box(ux + 0.8, uy + 0.8, uz + 1.01, 0.3, 0.3, 0.02, 0)
        
    # 6 Wall-Mounted Plaza & Building Security Cameras (Phase 5)
    cctv_cameras = [
        (0.0, 80.8, 9.5, 0.0),          # Gate A
        (0.0, -80.8, 9.5, math.pi),     # Gate B
        (80.8, 0.0, 9.5, -math.pi/2),   # Gate C
        (-80.8, 0.0, 9.5, math.pi/2),    # Gate D
        (179.8, -11.0, 7.5, -math.pi/4), # Flagship Store rear corner
        (-8.0, 202.8, 7.2, 3*math.pi/4) # Laboratory entrance corridor
    ]
    
    for cc_idx, (cx, cy, cz, rot_z) in enumerate(cctv_cameras):
        def add_box_cctv(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rot_z), math.sin(rot_z)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((cx + rx, cy + ry, cz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box_cctv(0.12, 0.28, 0.08, 0.0, 0.14, 0.0, 0)
        add_box_cctv(0.2, 0.2, 0.15, 0.0, 0.28, -0.05, 0)
        add_box_cctv(0.16, 0.16, 0.08, 0.0, 0.28, -0.16, 1)
        add_box_cctv(0.04, 0.04, 0.04, 0.08, 0.22, -0.05, 2)
        
    # Phase 7: Water Bottle Refilling Stations
    refiller_positions = [
        (-142.0, -42.0, math.pi/2),   # Warmup Gym
        (72.0, -65.0, 0.0),            # South Pond deck
        (165.0, -22.0, -math.pi/2)     # Shop plaza
    ]
    
    for rx, ry, rz in refiller_positions:
        rz_h = get_terrain_height(rx, ry)
        
        def add_box_refiller(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx_rot = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry_rot = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((rx + rx_rot, ry + ry_rot, rz_h + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box_refiller(0.4, 0.4, 1.4, 0.0, 0.0, 0.7, 3)
        add_box_refiller(0.32, 0.02, 0.5, 0.0, 0.08, 0.95, 0)
        add_box_refiller(0.02, 0.24, 0.5, -0.15, -0.04, 0.95, 0)
        add_box_refiller(0.02, 0.24, 0.5, 0.15, -0.04, 0.95, 0)
        add_box_refiller(0.28, 0.22, 0.02, 0.0, -0.04, 0.72, 0)
        add_box_refiller(0.04, 0.04, 0.08, 0.0, -0.04, 1.16, 2)
        add_box_refiller(0.18, 0.02, 0.08, 0.0, -0.19, 1.3, 2)

    # Phase 8: Robotic Lawn Mowers & Charging Stations
    mower_positions = [
        (15.0, 110.0, 0.0),          # North Plaza Lawn
        (-15.0, -110.0, math.pi)     # South Plaza Lawn
    ]
    
    for mx, my, rz in mower_positions:
        mz = get_terrain_height(mx, my)
        
        def add_box_mower(lx, ly, lz, tx, ty, tz, mat):
            v_off = len(verts)
            cos_z, sin_z = math.cos(rz), math.sin(rz)
            for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                               (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
                rx = (tx + dx) * cos_z - (ty + dy) * sin_z
                ry = (tx + dx) * sin_z + (ty + dy) * cos_z
                verts.append((mx + rx, my + ry, mz + tz + dz))
            faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
            faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
            faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
            faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
            faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
            faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
            for _ in range(6): face_mats.append(mat)
            
        add_box_mower(0.7, 0.7, 0.05, 0.0, 0.0, 0.025, 3)
        add_box_mower(0.5, 0.3, 0.4, 0.0, 0.2, 0.25, 0)
        add_box_mower(0.04, 0.04, 0.04, 0.0, 0.2, 0.47, 2)
        
        add_box_mower(0.48, 0.38, 0.18, 0.0, -0.05, 0.14, 0)
        add_box_mower(0.52, 0.06, 0.1, 0.0, -0.23, 0.1, 1)
        add_box_mower(0.06, 0.06, 0.02, 0.0, -0.05, 0.24, 2)
        for wx in [-0.22, 0.22]:
            for wy in [-0.15, 0.15]:
                add_box_mower(0.04, 0.1, 0.1, wx, wy - 0.05, 0.05, 0)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_glass)
    obj.data.materials.append(material_neon_cyan)
    obj.data.materials.append(material_concrete)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_climbing_and_obstacles(name, material_concrete, material_tartan, material_wood, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = -135.0, 65.0
    cz = get_terrain_height(cx, cy)
    
    add_box(cx, cy, cz + 3.0, 6.0, 0.8, 6.0, 0, rz=0.1)
    add_box(cx + 1.0, cy + 0.3, cz + 3.0, 4.0, 1.2, 5.0, 0, rz=0.25)
    add_box(cx, cy - 2.2, cz + 0.2, 6.8, 3.6, 0.4, 1, rz=0.1)
    
    random.seed(9999)
    for hold in range(30):
        hx = cx + random.uniform(-2.5, 2.5)
        hy = cy + random.uniform(-0.3, 0.3)
        hz = cz + random.uniform(1.0, 5.5)
        add_box(hx, hy, hz, 0.15, 0.15, 0.15, random.choice([2, 3]))
        # Difficulty tag plates
        if hold % 4 == 0:
            add_box(hx + 0.12, hy, hz - 0.05, 0.08, 0.08, 0.02, 0)
        
    bx, by = cx - 12.0, cy
    bz = get_terrain_height(bx, by)
    add_box(bx, by, bz + 0.4, 4.0, 0.2, 0.15, 2)
    add_box(bx - 1.8, by, bz + 0.2, 0.15, 0.15, 0.4, 3)
    add_box(bx + 1.8, by, bz + 0.2, 0.15, 0.15, 0.4, 3)
    
    rx, ry = cx - 8.0, cy - 5.0
    rz_net = get_terrain_height(rx, ry)
    add_cylinder_between_points(verts, faces, face_mats, 2, (rx - 1.5, ry, rz_net), (rx, ry, rz_net + 3.2), 0.12, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (rx + 1.5, ry, rz_net), (rx, ry, rz_net + 3.2), 0.12, steps=4)
    for ny in range(5):
        frac = ny / 4.0
        p_l = (rx - 1.5 * (1 - frac), ry, rz_net + 3.2 * frac)
        p_r = (rx + 1.5 * (1 - frac), ry, rz_net + 3.2 * frac)
        add_cylinder_between_points(verts, faces, face_mats, 3, p_l, p_r, 0.03, steps=3)
        
    # Steel tension cables and concrete ground anchors
    add_cylinder_between_points(verts, faces, face_mats, 3, (rx, ry, rz_net + 3.2), (rx - 3.0, ry, rz_net), 0.02, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 3, (rx, ry, rz_net + 3.2), (rx + 3.0, ry, rz_net), 0.02, steps=3)
    add_box(rx - 3.0, ry, rz_net + 0.1, 0.3, 0.3, 0.2, 0)
    add_box(rx + 3.0, ry, rz_net + 0.1, 0.3, 0.3, 0.2, 0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_tartan)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_sector_markings_and_gates(name, material_neon_cyan, material_concrete, material_metal):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    tc_x, tc_y = 20.0, -15.0
    for radius in [30.0, 40.0, 50.0, 60.0, 70.0, 80.0]:
        v_arc = len(verts)
        num_pts = 20
        sector_ang_start = -math.pi / 6
        sector_ang_end = math.pi / 6
        for pt in range(num_pts):
            ang = sector_ang_start + pt * (sector_ang_end - sector_ang_start) / (num_pts - 1)
            ax = tc_x + radius * math.cos(ang)
            ay = tc_y + radius * math.sin(ang)
            verts.append((ax, ay, 0.04))
            
        for pt in range(num_pts - 1):
            p1 = verts[v_arc + pt]
            p2 = verts[v_arc + pt + 1]
            add_cylinder_between_points(verts, faces, face_mats, 0, p1, p2, 0.08, steps=3)
            
    sx, sy = 0.0, -142.0
    sz = get_terrain_height(sx, sy)
    for lane in range(6):
        lx = sx - 5.0 + lane * 2.0
        add_box(lx, sy, sz + 0.05, 1.2, 4.0, 0.1, 1)
        add_box(lx - 0.5, sy, sz + 1.25, 0.1, 0.1, 2.4, 2)
        add_box(lx + 0.5, sy, sz + 1.25, 0.1, 0.1, 2.4, 2)
        add_box(lx, sy, sz + 2.45, 1.1, 0.1, 0.1, 2)
        # Glowing green/cyan status indicator panel
        add_box(lx, sy - 0.05, sz + 2.38, 0.2, 0.02, 0.1, 0)
        add_box(lx, sy, sz + 0.8, 0.2, 0.2, 0.8, 2)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj.data.materials.append(material_neon_cyan)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj


def create_training_ramp(name, material_tartan, material_concrete, material_metal, material_lines):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    cx = -225.0
    y_start = -35.0
    y_end = 35.0
    length = y_end - y_start
    width = 5.0
    height_max = 3.5
    
    # Concrete ramp wedge
    v_start = len(verts)
    verts.append((cx - width/2, y_start, 0.0))
    verts.append((cx + width/2, y_start, 0.0))
    verts.append((cx + width/2, y_end, 0.0))
    verts.append((cx - width/2, y_end, 0.0))
    verts.append((cx - width/2, y_start, 0.1))
    verts.append((cx + width/2, y_start, 0.1))
    verts.append((cx + width/2, y_end, height_max))
    verts.append((cx - width/2, y_end, height_max))
    
    faces.append((v_start + 0, v_start + 1, v_start + 5, v_start + 4))
    faces.append((v_start + 1, v_start + 2, v_start + 6, v_start + 5))
    faces.append((v_start + 2, v_start + 3, v_start + 7, v_start + 6))
    faces.append((v_start + 3, v_start + 0, v_start + 4, v_start + 7))
    faces.append((v_start + 0, v_start + 3, v_start + 2, v_start + 1))
    faces.append((v_start + 4, v_start + 5, v_start + 6, v_start + 7))
    for _ in range(6): face_mats.append(1)
    
    # Tartan track overlay
    v_track = len(verts)
    verts.append((cx - width/2, y_start, 0.11))
    verts.append((cx + width/2, y_start, 0.11))
    verts.append((cx + width/2, y_end, height_max + 0.01))
    verts.append((cx - width/2, y_end, height_max + 0.01))
    faces.append((v_track + 0, v_track + 1, v_track + 2, v_track + 3))
    face_mats.append(0)
    
    # 4 lane lines along the slope
    num_lanes = 3
    lane_w = width / num_lanes
    for l in range(num_lanes + 1):
        lx = cx - width/2 + l * lane_w
        v_line = len(verts)
        verts.append((lx - 0.04, y_start, 0.12))
        verts.append((lx + 0.04, y_start, 0.12))
        verts.append((lx + 0.04, y_end, height_max + 0.02))
        verts.append((lx - 0.04, y_end, height_max + 0.02))
        faces.append((v_line + 0, v_line + 1, v_line + 2, v_line + 3))
        face_mats.append(3)
        
    # Underneath concrete pillars
    num_pillars = 5
    for p in range(1, num_pillars):
        t = p / num_pillars
        py = y_start + t * length
        ph = 0.1 + t * (height_max - 0.1)
        add_box(cx, py, ph / 2, width + 0.4, 0.8, ph, 1)
        
    # Safety side railings
    for sx in [cx - width/2 - 0.05, cx + width/2 + 0.05]:
        num_posts = 10
        posts_pts = []
        for p in range(num_posts):
            t = p / (num_posts - 1)
            py = y_start + t * length
            ph = 0.1 + t * (height_max - 0.1)
            p_base = (sx, py, ph)
            p_top = (sx, py, ph + 1.1)
            posts_pts.append((p_base, p_top))
            add_cylinder_between_points(verts, faces, face_mats, 2, p_base, p_top, 0.04, steps=4)
            
        for p in range(num_posts - 1):
            add_cylinder_between_points(verts, faces, face_mats, 2, posts_pts[p][1], posts_pts[p+1][1], 0.04, steps=4)
            
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_tartan)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_lines)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_calisthenics_gym(name, material_rubber, material_metal, material_neon):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx = -150.0
    cy = -50.0
    
    # 1. Rubber base pad
    add_box(cx, cy, 0.05, 15.0, 15.0, 0.1, 0)
    
    # 2. Parallel bars
    for dx in [-4.0, -2.5]:
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx - 0.4, cy - 1.5, 0.1), (cx + dx - 0.4, cy - 1.5, 1.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx - 0.4, cy + 1.5, 0.1), (cx + dx - 0.4, cy + 1.5, 1.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx - 0.4, cy - 1.5, 1.2), (cx + dx - 0.4, cy + 1.5, 1.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx + 0.4, cy - 1.5, 0.1), (cx + dx + 0.4, cy - 1.5, 1.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx + 0.4, cy + 1.5, 0.1), (cx + dx + 0.4, cy + 1.5, 1.2), 0.05, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + dx + 0.4, cy - 1.5, 1.2), (cx + dx + 0.4, cy + 1.5, 1.2), 0.05, steps=4)

    # 3. Pull-up rig columns
    col_coords = [(cx + 2.0, cy - 2.0), (cx + 5.0, cy - 2.0), (cx + 5.0, cy + 2.0), (cx + 2.0, cy + 2.0)]
    for cc in col_coords:
        add_box(cc[0], cc[1], 1.35, 0.12, 0.12, 2.7, 1)
        add_box(cc[0], cc[1], 2.72, 0.14, 0.14, 0.04, 2)
        
    # Horizontal pull-up bars
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.0, cy - 2.0, 1.8), (cx + 5.0, cy - 2.0, 1.8), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 5.0, cy - 2.0, 2.2), (cx + 5.0, cy + 2.0, 2.2), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 5.0, cy + 2.0, 2.5), (cx + 2.0, cy + 2.0, 2.5), 0.04, steps=4)
    for s in range(5):
        ty = cy - 2.0 + (s / 4.0) * 4.0
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.0, ty, 2.4), (cx + 5.0, ty, 2.4), 0.035, steps=4)

    # 4. Gymnastic rings
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.0, cy, 2.5), (cx + 2.0, cy - 0.4, 2.5), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.0, cy - 0.3, 2.5), (cx + 2.0, cy - 0.3, 1.5), 0.015, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.0, cy - 0.1, 2.5), (cx + 2.0, cy - 0.1, 1.5), 0.015, steps=3)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx + 2.0, cy - 0.3, 1.45), (0.16, 0.04, 0.16), rings=2, segments=4)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx + 2.0, cy - 0.1, 1.45), (0.16, 0.04, 0.16), rings=2, segments=4)

    # 5. Swedish wall
    for i in range(7):
        hz = 0.4 + i * 0.3
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 2.0, cy - 2.0, hz), (cx - 2.0, cy - 4.5, hz), 0.03, steps=4)
    add_box(cx - 2.0, cy - 2.0, 1.25, 0.08, 0.08, 2.5, 1)
    add_box(cx - 2.0, cy - 4.5, 1.25, 0.08, 0.08, 2.5, 1)
    add_box(cx - 2.8, cy - 3.25, 0.6, 1.2, 0.6, 0.05, 1)
    
    # Phase 10: Wall-Ball Target Poles (Medicine Ball target plates)
    for target_offset, target_h in [(-5.2, 2.7), (-6.0, 3.0)]:
        add_cylinder_between_points(verts, faces, face_mats, 1, (cx + target_offset, cy + 4.5, 0.1), (cx + target_offset, cy + 4.5, target_h + 0.2), 0.04, steps=4)
        add_sphere_ellipsoid(verts, faces, face_mats, 2, (cx + target_offset, cy + 4.45, target_h), (0.24, 0.03, 0.24), rings=3, segments=4)

    # 6. Dumbbells rack with physical weight progression
    add_box(cx + 4.0, cy - 4.5, 0.4, 0.8, 2.5, 0.08, 1)
    add_box(cx + 4.0, cy - 4.5, 0.7, 0.8, 2.5, 0.08, 1)
    for idx, dy_offset in enumerate([-1.0, -0.5, 0.0, 0.5, 1.0]):
        db_radius = 0.04 + idx * 0.016
        add_cylinder_between_points(verts, faces, face_mats, 0, (cx+3.8, cy-4.5+dy_offset, 0.75), (cx+4.2, cy-4.5+dy_offset, 0.75), db_radius, steps=4)
        
    # 7. Hanging Punching Bags
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 5.0, cy - 2.0, 2.5), (cx + 5.0, cy - 2.0, 2.0), 0.02, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx + 5.0, cy - 2.0, 2.0), (cx + 5.0, cy - 2.0, 0.8), 0.35, steps=5)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 5.0, cy + 2.0, 2.5), (cx + 5.0, cy + 2.0, 2.0), 0.02, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx + 5.0, cy + 2.0, 2.0), (cx + 5.0, cy + 2.0, 0.8), 0.35, steps=5)
    
    # 8. Custom workout mats
    add_box(cx - 3.0, cy + 4.5, 0.12, 1.5, 3.0, 0.04, 2)
    add_box(cx + 1.0, cy + 4.5, 0.12, 1.5, 3.0, 0.04, 0)
    
    # Phase 3 gym detailing props: kettlebells, medicine balls, and chalk bin
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx + 3.0, cy - 6.0, 0.2), (0.12, 0.12, 0.12), rings=3, segments=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 2.9, cy - 6.0, 0.3), (cx + 3.1, cy - 6.0, 0.3), 0.02, steps=3)
    add_sphere_ellipsoid(verts, faces, face_mats, 1, (cx + 3.4, cy - 5.8, 0.22), (0.16, 0.16, 0.16), rings=3, segments=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 3.3, cy - 5.8, 0.36), (cx + 3.5, cy - 5.8, 0.36), 0.02, steps=3)
    add_sphere_ellipsoid(verts, faces, face_mats, 0, (cx - 5.0, cy - 4.0, 0.25), (0.2, 0.2, 0.2), rings=3, segments=4)
    add_sphere_ellipsoid(verts, faces, face_mats, 2, (cx - 4.5, cy - 4.2, 0.2), (0.16, 0.16, 0.16), rings=3, segments=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 1.0, cy - 1.0, 0.1), (cx - 1.0, cy - 1.0, 0.95), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 1.0, cy - 1.0, 0.95), (cx - 1.0, cy - 1.0, 1.0), 0.22, steps=4)
    add_box(cx - 1.0, cy - 1.0, 0.95, 0.4, 0.4, 0.1, 1)
    add_box(cx - 1.0, cy - 1.0, 0.98, 0.36, 0.36, 0.04, 2)

    # Phase 6: 4 detailed rolled-up gymnastics mats
    # 2 horizontal stacked mats
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx - 4.5, cy - 6.0, 0.22), (cx - 3.1, cy - 6.0, 0.22), 0.16, steps=6)
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx - 4.4, cy - 6.0, 0.50), (cx - 3.2, cy - 6.0, 0.50), 0.15, steps=6)
    # 2 vertical leaning mats
    add_cylinder_between_points(verts, faces, face_mats, 0, (cx - 1.7, cy - 4.8, 0.1), (cx - 1.7, cy - 4.4, 1.4), 0.15, steps=6)
    # Phase 9: Gym Training Bands & Ropes Rack
    rack_x, rack_y = cx - 2.0, cy - 5.2
    # Metal stand board (index 1 - metal)
    add_box(rack_x, rack_y, 0.9, 0.1, 0.8, 1.6, 1)
    # Hooks & hanging bands (index 2 - neon for bright colors, index 0 for dark)
    for h_y, hz_val, band_mat in [(-0.2, 1.3, 2), (0.2, 1.1, 0), (-0.1, 0.8, 2)]:
        # Hook sticking out
        add_box(rack_x + 0.1, rack_y + h_y, hz_val, 0.16, 0.03, 0.03, 1)
        # Hanging loop representing band
        add_box(rack_x + 0.18, rack_y + h_y, hz_val - 0.22, 0.03, 0.08, 0.4, band_mat)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_rubber)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_park_outdoor_gym(name, material_rubber, material_metal, material_wood, material_light, material_neon):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx, cy = 120.0, -140.0
    cz = get_terrain_height(cx, cy)
    
    add_box(cx, cy, cz + 0.05, 18.0, 10.0, 0.1, 0)
    
    col_coords = [(cx - 5.0, cy - 2.0), (cx - 2.0, cy - 2.0), (cx - 2.0, cy + 2.0), (cx - 5.0, cy + 2.0)]
    for cc in col_coords:
        add_box(cc[0], cc[1], cz + 1.25, 0.12, 0.12, 2.5, 1)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 5.0, cy - 2.0, cz + 2.3), (cx - 2.0, cy - 2.0, cz + 2.3), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 5.0, cy + 2.0, cz + 2.3), (cx - 2.0, cy + 2.0, cz + 2.3), 0.04, steps=4)
    for s in range(5):
        tx = cx - 5.0 + (s / 4.0) * 3.0
        add_cylinder_between_points(verts, faces, face_mats, 1, (tx, cy - 2.0, cz + 2.3), (tx, cy + 2.0, cz + 2.3), 0.03, steps=4)
        
    mx, my = cx + 2.0, cy - 3.0
    add_box(mx, my, cz + 0.6, 0.2, 0.2, 1.2, 1)
    add_box(mx, my + 0.3, cz + 0.5, 0.6, 0.6, 0.1, 2)
    add_box(mx, my + 0.6, cz + 0.9, 0.6, 0.1, 0.6, 2)
    add_cylinder_between_points(verts, faces, face_mats, 1, (mx, my, cz + 1.1), (mx - 0.4, my + 0.3, cz + 1.1), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (mx - 0.4, my + 0.3, cz + 1.1), (mx - 0.4, my + 0.3, cz + 0.6), 0.04, steps=4)
    
    bx, by = cx + 2.0, cy + 3.0
    add_box(bx, by, cz + 0.5, 0.15, 0.8, 0.9, 1)
    add_box(bx, by - 0.3, cz + 0.95, 0.3, 0.3, 0.08, 5)
    add_box(bx, by + 0.3, cz + 1.05, 0.4, 0.05, 0.05, 1)
    
    add_box(cx + 6.0, cy - 2.0, cz + 0.2, 0.8, 0.8, 0.4, 2)
    add_box(cx + 6.0, cy, cz + 0.3, 0.8, 0.8, 0.6, 2)
    add_box(cx + 6.0, cy + 2.0, cz + 0.4, 0.8, 0.8, 0.8, 2)
    
    sx, sy = cx - 7.5, cy
    add_box(sx, sy, cz + 0.9, 0.1, 0.1, 1.8, 1)
    add_box(sx, sy, cz + 1.6, 0.05, 1.6, 1.0, 5)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_rubber)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_neon)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_micro_detailing(name, material_metal, material_concrete, material_light, material_wood, material_tartan, material_greenery):
    # Set a deterministic seed for organic elements
    random.seed(42)
    
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rx_rot=0.0, ry_rot=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx_rot), math.sin(rx_rot)
        cos_y, sin_y = math.cos(ry_rot), math.sin(ry_rot)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    # 1. Spectator Seat Bolts (approx. 8,600 elements)
    for row in range(6):
        radius = 42.0 + row * 1.5
        z_level = 2.0 + row * 0.8
        num_seats = int(2 * math.pi * radius / 0.8)
        for s in range(num_seats):
            ang = s * 2 * math.pi / num_seats
            sx = radius * math.cos(ang)
            sy = radius * math.sin(ang)
            for dx, dy in [(-0.15, -0.15), (0.15, -0.15), (0.15, 0.15), (-0.15, 0.15)]:
                add_box(sx + dx, sy + dy, z_level - 0.1, 0.02, 0.02, 0.04, 0)
                
    # 2. Warmup Track Tick Marks (approx. 1,600 elements)
    for lane in range(4):
        lx = -220.0 + lane * 1.22
        for tick in range(400):
            ty = -80.0 + tick * 0.4
            tz = get_terrain_height(lx, ty)
            add_box(lx, ty, tz + 0.01, 0.08, 0.01, 0.01, 2)
            
    # 3. Fallen Sakura Leaves (approx. 4,000 elements)
    sakura_positions = [
        (-82.0, -60.0), (-82.0, -20.0), (-82.0, 20.0), (-82.0, 60.0),
        (-62.0, -60.0), (-62.0, -20.0), (-62.0, 20.0), (-62.0, 60.0),
        (62.0, -60.0), (62.0, -20.0), (62.0, 20.0), (62.0, 60.0),
        (82.0, -60.0), (82.0, -20.0), (82.0, 20.0), (82.0, 60.0)
    ]
    for tx, ty in sakura_positions:
        for leaf in range(250):
            ang = leaf * 137.5 * math.pi / 180.0
            r = 0.5 + 4.0 * math.sqrt(leaf / 250.0)
            lx = tx + r * math.cos(ang)
            ly = ty + r * math.sin(ang)
            # Perfect grounding to the local terrain height
            tz = get_terrain_height(lx, ly)
            # Add subtle 3D tilt and Z-offset to prevent Z-fighting
            rx_val = (random.random() - 0.5) * 0.24
            ry_val = (random.random() - 0.5) * 0.24
            z_val = tz + 0.01 + random.random() * 0.008
            add_box(lx, ly, z_val, 0.08, 0.06, 0.005, 4, rx_rot=rx_val, ry_rot=ry_val, rz=ang)
            
    # 3b. Fallen Maple & Greenery Leaves (approx. 2,000 elements)
    maple_positions = [
        (-120.0, -180.0), (-140.0, -100.0), (-160.0, -50.0), (-180.0, 50.0),
        (120.0, 180.0), (140.0, 100.0), (160.0, 50.0), (180.0, -50.0)
    ]
    for tx, ty in maple_positions:
        for leaf in range(120):
            ang = leaf * 137.5 * math.pi / 180.0
            r = 0.5 + 3.5 * math.sqrt(leaf / 120.0)
            lx = tx + r * math.cos(ang)
            ly = ty + r * math.sin(ang)
            # Perfect grounding to the local terrain height
            tz = get_terrain_height(lx, ly)
            # Add subtle 3D tilt and Z-offset to prevent Z-fighting
            rx_val = (random.random() - 0.5) * 0.24
            ry_val = (random.random() - 0.5) * 0.24
            z_val = tz + 0.01 + random.random() * 0.008
            leaf_mat = 4 if leaf % 2 == 0 else 5
            add_box(lx, ly, z_val, 0.07, 0.05, 0.005, leaf_mat, rx_rot=rx_val, ry_rot=ry_val, rz=ang)

    # 4. LED Path lights (approx. 800 elements)
    for s in range(400):
        ang = s * 2 * math.pi / 400
        px1 = 76.0 * math.cos(ang)
        py1 = 76.0 * math.sin(ang)
        pz1 = get_terrain_height(px1, py1)
        add_box(px1, py1, pz1 + 0.02, 0.08, 0.08, 0.02, 2)
        px2 = 84.0 * math.cos(ang)
        py2 = 84.0 * math.sin(ang)
        pz2 = get_terrain_height(px2, py2)
        add_box(px2, py2, pz2 + 0.02, 0.08, 0.08, 0.02, 2)
        
    # Organic Moss Tufts (approx. 200 elements, index 5 - material_greenery)
    # North-facing river curb sections (damp areas)
    for i in [10, 15, 20, 25, 30, 35, 40]:
        x1, y1 = RIVER_POINTS[i]
        x2, y2 = RIVER_POINTS[i+1]
        z_seg = RIVER_Z[i]
        mx, my = (x1 + x2)/2, (y1 + y2)/2
        dx, dy = x2 - x1, y2 - y1
        length = math.hypot(dx, dy)
        ux, uy = -dy/length, dx/length
        ang = math.atan2(dy, dx)
        
        # Left curb (damp concrete curb)
        lcx, lcy = mx - ux * 9.2, my - uy * 9.2
        # Right curb
        rcx, rcy = mx + ux * 9.2, my + uy * 9.2
        
        for s_m in range(3):
            off_val = -0.3 + s_m * 0.3
            # Left curb moss clumps
            add_box(lcx + off_val * ux, lcy + off_val * uy, z_seg + 0.36, 0.12, 0.12, 0.04, 5, rz=ang)
            add_box(lcx + off_val * ux + 0.04, lcy + off_val * uy - 0.04, z_seg + 0.38, 0.08, 0.08, 0.06, 5, rz=ang)
            # Right curb moss clumps
            add_box(rcx + off_val * ux, rcy + off_val * uy, z_seg + 0.36, 0.12, 0.12, 0.04, 5, rz=ang)
            add_box(rcx + off_val * ux - 0.04, rcy + off_val * uy + 0.04, z_seg + 0.38, 0.08, 0.08, 0.06, 5, rz=ang)
            
    # Monorail station concrete foundations (Pillar bases and stair foundations)
    # Pillar 1 foundation at 172.0, -35.0, 0.5
    for dx, dy in [(-0.5, 0.0), (0.5, 0.0), (0.0, -0.5), (0.0, 0.5)]:
        add_box(172.0 + dx, -35.0 + dy, 0.52, 0.25, 0.25, 0.04, 5)
        add_box(172.0 + dx + 0.03, -35.0 + dy - 0.03, 0.54, 0.15, 0.15, 0.06, 5)
        
    # Pillar 2 foundation at 188.0, -35.0, 0.5
    for dx, dy in [(-0.5, 0.0), (0.5, 0.0), (0.0, -0.5), (0.0, 0.5)]:
        add_box(188.0 + dx, -35.0 + dy, 0.52, 0.25, 0.25, 0.04, 5)
        add_box(188.0 + dx - 0.03, -35.0 + dy + 0.03, 0.54, 0.15, 0.15, 0.06, 5)
        
    # Stair base at 170.0, -21.0, 0.0
    add_box(170.0, -21.0, 0.02, 0.5, 0.5, 0.04, 5)
    add_box(170.0 - 0.2, -21.2, 0.03, 0.3, 0.3, 0.06, 5)
    add_box(170.0 + 0.25, -20.8, 0.02, 0.4, 0.4, 0.04, 5)
    
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_concrete)
    obj.data.materials.append(material_light)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_tartan)
    obj.data.materials.append(material_greenery)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_physio_recovery_zone(name, material_fabric, material_wood, material_metal, material_water):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx = -150.0
    cy = 50.0
    
    for tx_offset in [-4.0, 4.0]:
        tx = cx + tx_offset
        ty = cy
        
        # Triangular tent
        v_tent = len(verts)
        verts.append((tx - 3.0, ty - 3.0, 0.0))
        verts.append((tx + 3.0, ty - 3.0, 0.0))
        verts.append((tx + 3.0, ty + 3.0, 0.0))
        verts.append((tx - 3.0, ty + 3.0, 0.0))
        verts.append((tx, ty - 3.0, 2.5))
        verts.append((tx, ty + 3.0, 2.5))
        
        faces.append((v_tent + 0, v_tent + 4, v_tent + 5, v_tent + 3))
        face_mats.append(0)
        faces.append((v_tent + 1, v_tent + 2, v_tent + 5, v_tent + 4))
        face_mats.append(0)
        faces.append((v_tent + 0, v_tent + 1, v_tent + 4))
        face_mats.append(0)
        faces.append((v_tent + 3, v_tent + 5, v_tent + 2))
        face_mats.append(0)

        # Massage Table
        add_box(tx, ty, 0.35, 1.0, 2.0, 0.6, 1)
        add_box(tx, ty, 0.68, 0.96, 1.96, 0.1, 4)
        add_box(tx, ty + 0.8, 0.76, 0.4, 0.3, 0.06, 4)

        # Ice recovery tub
        tub_x = tx + (4.0 if tx_offset > 0 else -4.0)
        tub_y = ty + 1.0
        add_box(tub_x, tub_y, 0.4, 1.2, 1.6, 0.8, 2)
        add_box(tub_x, tub_y, 0.75, 1.12, 1.52, 0.02, 3)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_fabric)
    obj.data.materials.append(material_wood)
    obj.data.materials.append(material_metal)
    obj.data.materials.append(material_water)
    obj.data.materials.append(bpy.data.materials.get("Stadium_Blue") or material_fabric)
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
    return obj

def create_recovery_juice_bar(name, material_wood, material_metal, material_fabric, material_light):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    cx = -150.0
    cy = 62.0
    
    add_box(cx, cy, 1.6, 4.0, 3.0, 3.2, 0)
    add_box(cx, cy - 1.48, 1.4, 3.2, 0.1, 1.2, 2)
    add_box(cx, cy - 1.55, 0.9, 3.4, 0.4, 0.1, 1)
    
    add_box(cx, cy - 2.1, 2.3, 3.6, 1.2, 0.08, 2)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx - 1.8, cy - 1.5, 1.8), (cx - 1.8, cy - 2.6, 2.2), 0.04, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 1, (cx + 1.8, cy - 1.5, 1.8), (cx + 1.8, cy - 2.6, 2.2), 0.04, steps=4)
    
    add_box(cx, cy - 1.52, 2.8, 1.8, 0.06, 0.5, 3)
    
    for sx in [cx - 1.0, cx + 1.0]:
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx - 0.2, cy - 2.4, 0.05), (sx - 0.2, cy - 2.4, 0.75), 0.03, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx + 0.2, cy - 2.4, 0.05), (sx + 0.2, cy - 2.4, 0.75), 0.03, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 1, (sx, cy - 2.6, 0.05), (sx, cy - 2.6, 0.75), 0.03, steps=4)
        add_box(sx, cy - 2.46, 0.78, 0.5, 0.5, 0.06, 0)
        
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(material_wood)     # 0
    obj.data.materials.append(material_metal)    # 1
    obj.data.materials.append(material_fabric)   # 2
    obj.data.materials.append(material_light)    # 3
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj


def create_premium_realism_details(name, mat_concrete, mat_wood, mat_metal, mat_glass, mat_light, mat_neon_cyan, mat_lines, mat_tartan, mat_water, mat_greenery, mat_sakura_blossom):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rx_rot=0.0, ry_rot=0.0, rz=0.0):
        v_off = len(verts)
        cos_x, sin_x = math.cos(rx_rot), math.sin(rx_rot)
        cos_y, sin_y = math.cos(ry_rot), math.sin(ry_rot)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for lv in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                   (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            x1 = lv[0] * cos_y - lv[2] * sin_y
            z1 = lv[0] * sin_y + lv[2] * cos_y
            y2 = lv[1] * cos_x - z1 * sin_x
            z2 = lv[1] * sin_x + z1 * cos_x
            x3 = x1 * cos_z - y2 * sin_z
            y3 = x1 * sin_z + y2 * cos_z
            verts.append((bx + x3, by + y3, bz + z2))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)
        
    # 1. Vegetation & Biodiversity - Fallen Leaves (scattered sakura pink & orange leaves around trees & paths)
    leaf_centers = [
        (-82.0, -40.0), (82.0, -40.0), (-82.0, 40.0), (82.0, 40.0),
        (-70.0, -118.0), (70.0, -118.0), (180.0, -20.0), (180.0, 20.0),
        (-150.0, -50.0), (-130.0, 50.0), (-180.0, 45.0), (-210.0, -40.0)
    ]
    for idx, (lx, ly) in enumerate(leaf_centers):
        for leaf_idx in range(8):
            ang = leaf_idx * (2 * math.pi / 8) + 0.3 * idx
            dist = 1.2 + 2.5 * math.sin(leaf_idx)
            px = lx + dist * math.cos(ang)
            py = ly + dist * math.sin(ang)
            # Add small random Z offset and tilts to prevent Z-fighting
            pz = get_terrain_height(px, py) + 0.01 + random.random() * 0.012
            leaf_mat = 10 if leaf_idx % 2 == 0 else 7
            rx_val = (random.random() - 0.5) * 0.28
            ry_val = (random.random() - 0.5) * 0.28
            add_box(px, py, pz, 0.18, 0.12, 0.008, leaf_mat, rx_rot=rx_val, ry_rot=ry_val, rz=ang + 0.5)

    # 2. Monorail Platform & Plaza Paths - Yellow Tenji tactile warning tiles
    for tx in range(58, 83):
        add_box(tx, -124.0, 5.82, 0.8, 0.2, 0.015, 4)
    
    for ty in [-115.0, -110.0, 110.0, 115.0]:
        for tx in range(-15, 16, 2):
            add_box(tx, ty, get_terrain_height(tx, ty) + 0.05, 1.8, 0.3, 0.012, 4)

    # 3. Plaza & Entrances - U-shaped Metal Bicycle Racks & Retractable Bollards
    rack_positions = [(160.0, -30.0), (160.0, 30.0), (-120.0, -85.0), (-120.0, 85.0), (15.0, 185.0), (165.0, -10.0), (-165.0, -10.0)]
    for rx_base, ry_base in rack_positions:
        for rack_idx in range(3):
            rx = rx_base + rack_idx * 1.5
            ry = ry_base
            rz_base = get_terrain_height(rx, ry) + 0.05
            add_cylinder_between_points(verts, faces, face_mats, 2, (rx, ry - 0.4, rz_base), (rx, ry - 0.4, rz_base + 1.0), 0.04, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 2, (rx, ry + 0.4, rz_base), (rx, ry + 0.4, rz_base + 1.0), 0.04, steps=4)
            add_cylinder_between_points(verts, faces, face_mats, 2, (rx, ry - 0.4, rz_base + 1.0), (rx, ry + 0.4, rz_base + 1.0), 0.04, steps=4)

    bollard_gates = [
        [(-6.0 + i * 2.0, 158.0) for i in range(7)],
        [(-6.0 + i * 2.0, -158.0) for i in range(7)],
        [(155.0, -6.0 + i * 2.0) for i in range(7)],
        [(-155.0, -6.0 + i * 2.0) for i in range(7)]
    ]
    for gate in bollard_gates:
        for bx, by in gate:
            bz = get_terrain_height(bx, by) + 0.02
            add_cylinder_between_points(verts, faces, face_mats, 2, (bx, by, bz), (bx, by, bz + 0.75), 0.12, steps=6)
            add_cylinder_between_points(verts, faces, face_mats, 4, (bx, by, bz + 0.75), (bx, by, bz + 0.82), 0.10, steps=6)

    bin_clusters = [
        (15.0, 115.0), (-15.0, -115.0), (170.0, 15.0), (-170.0, -15.0)
    ]
    for cx, cy in bin_clusters:
        cz = get_terrain_height(cx, cy) + 0.05
        mats = [5, 9, 4, 0]
        for idx, mat_idx in enumerate(mats):
            bx = cx - 0.6 + idx * 0.4
            add_box(bx, cy, cz + 0.45, 0.3, 0.3, 0.9, mat_idx)
            add_box(bx, cy - 0.11, cz + 0.8, 0.2, 0.09, 0.12, 2)

    # 4. River & Ecological - Water Flow Foam, Ducks & Koi Fish
    for f in range(6):
        fx = 220.0 + (f - 2.5) * 1.5
        fy = -181.0
        add_cylinder_between_points(verts, faces, face_mats, 4, (fx, fy, -0.65), (fx, fy - 1.5, -1.15), 0.12, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 5, (fx, fy - 1.6, -1.2), (fx, fy - 2.2, -1.2), 0.08, steps=3)

    duck_locations = []
    for d_idx in range(8):
        t_duck = 0.1 + d_idx * 0.11
        b0 = (1 - t_duck)**4
        b1 = 4 * (1 - t_duck)**3 * t_duck
        b2 = 6 * (1 - t_duck)**2 * t_duck**2
        b3 = 4 * (1 - t_duck) * t_duck**3
        b4 = t_duck**4
        tx = b0 * (-120.0) + b1 * (-125.0) + b2 * (-125.0) + b3 * (-125.0) + b4 * (-120.0)
        ty = b0 * 300.0 + b1 * 150.0 + b2 * 0.0 + b3 * (-150.0) + b4 * (-300.0)
        tz = b0 * 3.0 + b1 * 1.25 + b2 * (-0.5) + b3 * (-2.25) + b4 * (-4.0)
        duck_locations.append((tx + (d_idx % 3 - 1) * 3.0, ty, tz))
        
    for idx, (dx, dy, dz) in enumerate(duck_locations):
        add_box(dx, dy, dz + 0.08, 0.32, 0.18, 0.15, 0)
        add_box(dx, dy + 0.10, dz + 0.22, 0.11, 0.11, 0.11, 9)
        add_box(dx, dy + 0.18, dz + 0.22, 0.05, 0.08, 0.04, 4)

    for k in range(12):
        ang = k * (2 * math.pi / 12)
        kx = 100.0 + 8.0 * math.cos(ang) + 3.0 * math.sin(k * 2.1)
        ky = -178.0 + 8.0 * math.sin(ang) + 3.0 * math.cos(k * 1.7)
        kz = get_terrain_height(kx, ky) - 0.22
        fish_mat = 10 if k % 3 != 0 else 6
        add_sphere_ellipsoid(verts, faces, face_mats, fish_mat, (kx, ky, kz), (0.28, 0.08, 0.12), rings=3, segments=4)
        
    for pool_y in [-125.0, 125.0]:
        for k in range(4):
            kx = -20.0 + k * 12.0
            ky = pool_y
            kz = 0.05
            add_sphere_ellipsoid(verts, faces, face_mats, 10, (kx, ky, kz), (0.22, 0.06, 0.09), rings=3, segments=4)

    # 5. Warmup Campus - Starting Blocks, Sports Bags, Hurdles Trolley & Speed LED board
    for lane in range(4):
        ly = -48.0 + lane * 1.8
        lx = -130.0
        lz = get_terrain_height(lx, ly) + 0.05
        add_box(lx, ly, lz + 0.05, 0.6, 0.08, 0.04, 2)
        add_box(lx - 0.1, ly - 0.15, lz + 0.1, 0.12, 0.16, 0.08, 2, rz=0.2)
        add_box(lx + 0.1, ly + 0.15, lz + 0.1, 0.12, 0.16, 0.08, 2, rz=0.2)

    for lane in range(4):
        ly = -25.0 + lane * 1.22
        lx = 75.0
        lz = get_terrain_height(lx, ly) + 0.05
        add_box(lx, ly, lz + 0.05, 0.08, 0.6, 0.04, 2)
        add_box(lx - 0.15, ly - 0.1, lz + 0.1, 0.16, 0.12, 0.08, 2, rz=-0.2)
        add_box(lx + 0.15, ly + 0.1, lz + 0.1, 0.16, 0.12, 0.08, 2, rz=-0.2)

    bench_bag_spots = [
        (-180.0, -10.0), (-160.0, -20.0), (-160.0, 20.0), (-200.0, -20.0), (-200.0, 20.0)
    ]
    for idx, (bx, by) in enumerate(bench_bag_spots):
        bz = get_terrain_height(bx, by) + 0.45
        bag_mat = 10 if idx % 2 == 0 else 7
        add_box(bx, by + 0.2, bz + 0.1, 0.42, 0.24, 0.22, bag_mat, rz=0.4 * idx)
        add_cylinder_between_points(verts, faces, face_mats, 2, (bx + 0.2, by - 0.2, bz), (bx + 0.2, by - 0.2, bz + 0.18), 0.04, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 5, (bx - 0.2, by - 0.1, bz), (bx - 0.2, by - 0.1, bz + 0.15), 0.035, steps=4)

    tx, ty = -135.0, -35.0
    tz = get_terrain_height(tx, ty) + 0.05
    add_box(tx, ty, tz + 0.1, 1.2, 0.8, 0.08, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (tx - 0.55, ty - 0.35, tz + 0.1), (tx - 0.55, ty - 0.35, tz + 0.95), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (tx - 0.55, ty + 0.35, tz + 0.1), (tx - 0.55, ty + 0.35, tz + 0.95), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (tx - 0.55, ty - 0.35, tz + 0.95), (tx - 0.55, ty + 0.35, tz + 0.95), 0.03, steps=4)
    for dx, dy in [(-0.5, -0.35), (0.5, -0.35), (-0.5, 0.35), (0.5, 0.35)]:
        add_sphere_ellipsoid(verts, faces, face_mats, 0, (tx + dx, ty + dy, tz + 0.05), (0.08, 0.08, 0.08), rings=3, segments=4)
    for h_idx in range(4):
        hz = tz + 0.2 + h_idx * 0.18
        add_box(tx + 0.1, ty, hz + 0.6, 0.04, 0.8, 0.06, 6)
        add_cylinder_between_points(verts, faces, face_mats, 2, (tx + 0.1, ty - 0.38, hz), (tx + 0.1, ty - 0.38, hz + 0.6), 0.02, steps=4)
        add_cylinder_between_points(verts, faces, face_mats, 2, (tx + 0.1, ty + 0.38, hz), (tx + 0.1, ty + 0.38, hz + 0.6), 0.02, steps=4)

    lx, ly = 75.0, 31.0
    lz = get_terrain_height(lx, ly) + 0.05
    add_cylinder_between_points(verts, faces, face_mats, 2, (lx - 0.7, ly, lz), (lx - 0.7, ly, lz + 1.2), 0.06, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (lx + 0.7, ly, lz), (lx + 0.7, ly, lz + 1.2), 0.06, steps=4)
    add_box(lx, ly, lz + 1.8, 1.8, 0.2, 1.0, 2)
    add_box(lx, ly - 0.09, lz + 1.8, 1.6, 0.02, 0.8, 5)

    # 6. Stadium Interior - Spidercam overhead camera
    add_box(0.0, 0.0, 32.0, 1.2, 1.2, 0.8, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (0.0, 0.0, 31.6), (0.0, 0.0, 31.2), 0.2, steps=4)
    add_sphere_ellipsoid(verts, faces, face_mats, 3, (0.0, 0.0, 31.1), (0.18, 0.18, 0.18), rings=3, segments=4)
    for c_idx in range(4):
        ang = c_idx * (2 * math.pi / 4) + math.pi/4
        cx_c = 120.0 * math.cos(ang)
        cy_c = 120.0 * math.sin(ang)
        add_cylinder_between_points(verts, faces, face_mats, 2, (0.0, 0.0, 32.2), (cx_c, cy_c, 35.0), 0.02, steps=3)

    # 7. Lighting & FX - Emissive Firefly particles in park planter beds
    for firefly in range(12):
        f_ang = firefly * (2 * math.pi / 12)
        fx = 0.0 + 12.0 * math.cos(f_ang)
        fy = 140.0 + 12.0 * math.sin(f_ang)
        fz = get_terrain_height(fx, fy) + 0.8 + 0.4 * math.sin(firefly)
        add_sphere_ellipsoid(verts, faces, face_mats, 4, (fx, fy, fz), (0.08, 0.08, 0.08), rings=3, segments=4)

    # 8. Signage & Wayfinding - Minimalist Waypost Signage
    for px, py in [(0.0, -110.0), (0.0, 110.0)]:
        pz = get_terrain_height(px, py) + 0.05
        add_cylinder_between_points(verts, faces, face_mats, 2, (px, py, pz), (px, py, pz + 2.4), 0.08, steps=4)
        add_box(px, py - 0.25, pz + 2.1, 0.1, 0.6, 0.18, 1, rz=math.radians(30))
        add_box(px - 0.25, py, pz + 1.8, 0.6, 0.1, 0.18, 1, rz=math.radians(-45))
        add_box(px + 0.25, py, pz + 1.5, 0.6, 0.1, 0.18, 1, rz=math.radians(90))

    # 9. Architectural Detailing - HVAC louvers, expansion joints & truss flanges
    add_box(0.0, 182.0, 2.5, 3.0, 0.1, 1.2, 2)
    add_cylinder_between_points(verts, faces, face_mats, 2, (168.0, -10.0, 0.1), (168.0, -10.0, 9.8), 0.02, steps=3)
    add_cylinder_between_points(verts, faces, face_mats, 2, (168.0, -9.4, 0.1), (168.0, -9.4, 9.8), 0.02, steps=3)
    for step_h in range(30):
        add_cylinder_between_points(verts, faces, face_mats, 2, (168.0, -10.0, 0.3 * step_h), (168.0, -9.4, 0.3 * step_h), 0.015, steps=3)

    for i in range(16):
        ang = i * (2 * math.pi / 16)
        ex = 94.0 * math.cos(ang)
        ey = 80.0 * math.sin(ang)
        add_box(ex, ey, 11.5, 0.05, 0.05, 22.0, 2)

    for i in range(12):
        ang = i * (2 * math.pi / 12)
        fx = 93.0 * math.cos(ang)
        fy = 78.0 * math.sin(ang)
        fz = 25.5
        add_box(fx, fy, fz, 0.7, 0.7, 0.08, 2, rz=ang)
        for dx, dy in [(-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25)]:
            add_box(fx + dx, fy + dy, fz + 0.06, 0.08, 0.08, 0.08, 0, rz=ang)

    # 10. Athlete Props - wheeled Javelin storage rack & High Jump Mat
    add_box(-170.0, 30.0, 0.1, 1.2, 0.5, 0.8, 2)
    for jav in range(6):
        jx = -170.4 + jav * 0.16
        add_cylinder_between_points(verts, faces, face_mats, 6, (jx, 29.8, 0.2), (jx + 0.1, 30.2, 2.4), 0.018, steps=3)
        
    hm_z = get_terrain_height(-200.0, -30.0) + 0.05
    add_box(-200.0, -30.0, hm_z + 0.35, 4.0, 2.5, 0.7, 7)
    add_cylinder_between_points(verts, faces, face_mats, 2, (-202.2, -30.0, hm_z), (-202.2, -30.0, hm_z + 2.2), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 2, (-197.8, -30.0, hm_z), (-197.8, -30.0, hm_z + 2.2), 0.03, steps=4)
    add_cylinder_between_points(verts, faces, face_mats, 6, (-202.2, -30.0, hm_z + 1.8), (-197.8, -30.0, hm_z + 1.8), 0.015, steps=3)

    # Phase 8: Building Entrance Decorative Planters
    planter_positions = [
        (-145.0, -42.0), # Gym door flanking 1
        (-155.0, -42.0), # Gym door flanking 2
        (170.0, -8.0),   # Shop door flanking 1
        (170.0, -20.0)   # Shop door flanking 2
    ]
    
    for px, py in planter_positions:
        pz = get_terrain_height(px, py)
        # Concrete pot body (index 0 - concrete)
        add_box(px, py, pz + 0.35, 0.8, 0.8, 0.7, 0)
        # Dirt layer (index 1 - wood/dirt look)
        add_box(px, py, pz + 0.68, 0.72, 0.72, 0.04, 1)
        # Shrubbery block (index 9 - greenery)
        add_box(px, py, pz + 0.85, 0.65, 0.65, 0.3, 9)
        # Decorative pink blossoms (index 10 - sakura blossom)
        add_box(px - 0.15, py - 0.15, pz + 0.98, 0.12, 0.12, 0.12, 10)
        add_box(px + 0.15, py + 0.15, pz + 1.02, 0.14, 0.14, 0.14, 10)

    # Phase 9: Tourist Mascot Photobooth Standee
    photo_x, photo_y = 25.0, -85.0
    photo_z = get_terrain_height(photo_x, photo_y)
    
    # Cardboard mascot board (index 1 - wood)
    add_box(photo_x, photo_y, photo_z + 0.9, 1.4, 0.06, 1.8, 1)
    # Blue and Orange painted stripes representing mascot colors
    add_box(photo_x, photo_y - 0.032, photo_z + 1.1, 1.36, 0.01, 0.4, 7) # blue stripe (index 7)
    add_box(photo_x, photo_y - 0.034, photo_z + 0.6, 1.36, 0.01, 0.4, 10) # orange/red stripe (index 10)
    # Face cutout holes (black glass panel inserts)
    add_box(photo_x - 0.25, photo_y - 0.035, photo_z + 1.4, 0.25, 0.01, 0.32, 2)
    add_box(photo_x + 0.25, photo_y - 0.035, photo_z + 1.4, 0.25, 0.01, 0.32, 2)
    # Wooden support frames at back (A-frame easel)
    add_box(photo_x - 0.5, photo_y + 0.4, photo_z + 0.65, 0.06, 0.8, 1.3, 1, rz=math.radians(-30))
    add_box(photo_x + 0.5, photo_y + 0.4, photo_z + 0.65, 0.06, 0.8, 1.3, 1, rz=math.radians(-30))

    # Phase 9: Flagship Store Merchandising Mannequins
    mannequin_positions = [
        (164.5, -11.0, 7), # Mannequin 1 (blue shirt - index 7)
        (164.5, -13.0, 10) # Mannequin 2 (pink/orange shirt - index 10)
    ]
    for mx, my, shirt_mat in mannequin_positions:
        mz = get_terrain_height(mx, my)
        # Glass display pedestal (index 3 - glass)
        add_box(mx, my, mz + 0.03, 0.4, 0.4, 0.06, 3)
        # Metal display stand base/rod (index 2 - metal)
        add_box(mx, my, mz + 0.4, 0.02, 0.02, 0.7, 2)
        # Mannequin torso (shirt material)
        add_box(mx, my, mz + 1.05, 0.24, 0.18, 0.6, shirt_mat)
        # Mannequin neck and head (index 2 - metal/chrome)
        add_box(mx, my, mz + 1.4, 0.06, 0.06, 0.1, 2)
        add_sphere_ellipsoid(verts, faces, face_mats, 2, (mx, my, mz + 1.52), (0.1, 0.1, 0.12), rings=3, segments=4)

    # Phase 11: Curved Park Drinking Water Fountains
    fountain_spots = [
        (-15.0, 96.0),    # Near North entrance path
        (142.0, -112.0)   # East plaza near solar benches
    ]
    for fx, fy in fountain_spots:
        fz = get_terrain_height(fx, fy)
        # Concrete body column (index 0)
        add_box(fx, fy, fz + 0.45, 0.3, 0.3, 0.9, 0)
        # Metallic basin (index 2)
        add_box(fx, fy, fz + 0.92, 0.34, 0.34, 0.08, 2)
        # Chrome nozzle faucet (index 2)
        add_box(fx, fy - 0.08, fz + 1.0, 0.02, 0.04, 0.1, 2)
        # Water stream (index 8)
        add_box(fx, fy - 0.04, fz + 1.02, 0.01, 0.01, 0.06, 8)

    # Phase 12: Triple-Stream Recycling Waste Sorting Stations
    sorting_stations = [
        (-65.0, 15.0),   # West bridge entrance path
        (132.0, -85.0)   # East plaza path
    ]
    for sx, sy in sorting_stations:
        sz = get_terrain_height(sx, sy)
        # Concrete sorting pad (index 0)
        add_box(sx, sy, sz + 0.04, 0.45, 1.45, 0.08, 0)
        # General waste bin (index 2 - metal)
        add_box(sx, sy - 0.42, sz + 0.5, 0.35, 0.35, 0.84, 2)
        # Paper recycling bin (index 7 - blue/tartan)
        add_box(sx, sy, sz + 0.5, 0.35, 0.35, 0.84, 7)
        # Plastics/Cans bin (index 10 - orange/red)
        add_box(sx, sy + 0.42, sz + 0.5, 0.35, 0.35, 0.84, 10)
        # Label indicator flaps (index 2)
        for offset_y in [-0.42, 0.0, 0.42]:
            add_box(sx, sy + offset_y, sz + 0.94, 0.2, 0.2, 0.04, 2)
            
    # Phase 12: Building Maintenance Utility Storage Chests
    utility_chests = [
        (-152.0, -32.0), # Gym service door
        (170.0, -26.0)   # Shop back area
    ]
    for cx, cy in utility_chests:
        cz = get_terrain_height(cx, cy)
        # Foundation base slab (index 0)
        add_box(cx, cy, cz + 0.05, 1.4, 0.80, 0.1, 0)
        # Main heavy ribbed tool cabinet (index 2 - metal)
        add_box(cx, cy, cz + 0.52, 1.2, 0.70, 0.84, 2)
        # Wooden top lid panel (index 1 - wood)
        add_box(cx, cy, cz + 0.96, 1.24, 0.74, 0.06, 1)
        # Steel handles and locking padlocks (index 2)
        add_box(cx - 0.5, cy, cz + 0.6, 0.04, 0.12, 0.08, 2)
        add_box(cx + 0.5, cy, cz + 0.6, 0.04, 0.12, 0.08, 2)
        add_box(cx, cy - 0.36, cz + 0.85, 0.08, 0.02, 0.12, 2) # padlock lockbox

    # Phase 13: Pedestrian Wayfinding Map Boards
    map_boards = [
        (10.0, 92.0, math.radians(0)),     # North entrance junction
        (142.0, -96.0, math.radians(90))   # East solar benches plaza
    ]
    for mx, my, m_rot in map_boards:
        mz = get_terrain_height(mx, my)
        # Concrete base slab (index 0)
        add_box(mx, my, mz + 0.075, 1.2, 0.4, 0.15, 0, rz=m_rot)
        # Two metal posts (index 2)
        p_offset = 0.45
        cos_r, sin_r = math.cos(m_rot), math.sin(m_rot)
        for dx_p in [-p_offset, p_offset]:
            px = mx + dx_p * cos_r
            py = my + dx_p * sin_r
            add_cylinder_between_points(verts, faces, face_mats, 2, (px, py, mz + 0.15), (px, py, mz + 1.8), 0.04, steps=4)
        # Outer billboard frame (index 2 - metal)
        add_box(mx, my, mz + 1.25, 1.3, 0.16, 1.0, 2, rz=m_rot)
        # Directory map content sheet (index 1 - wood panel)
        add_box(mx, my, mz + 1.25, 1.22, 0.10, 0.92, 1, rz=m_rot)
        # Neon cyan top banner strip (index 5)
        add_box(mx, my, mz + 1.77, 1.24, 0.12, 0.06, 5, rz=m_rot)

    # Phase 13: Pathway Safety Retractable Bollards (Gym service driveway)
    gym_bollards = [
        (-142.0, -38.0),
        (-144.0, -38.0)
    ]
    for bx, by in gym_bollards:
        bz = get_terrain_height(bx, by)
        # Ground metal sleeve (index 0 - concrete)
        add_box(bx, by, bz + 0.02, 0.32, 0.32, 0.04, 0)
        # Steel post body (index 2 - metal)
        add_box(bx, by, bz + 0.45, 0.2, 0.2, 0.9, 2)
        # Warning top band (index 10 - red/sakura warning)
        add_box(bx, by, bz + 0.82, 0.22, 0.22, 0.08, 10)

    # Phase 13: Ground Drainage Cast-Iron Manhole Covers
    manhole_covers = [
        (25.0, 75.0),    # Main entrance plaza
        (-55.0, 10.0),   # West bridge entrance path
        (120.0, -90.0),  # East plaza path
        (160.0, -15.0)   # Shop front plaza
    ]
    for cx, cy in manhole_covers:
        cz = get_terrain_height(cx, cy)
        # Main square metal frame (index 2)
        add_box(cx, cy, cz + 0.01, 0.82, 0.82, 0.02, 2)
        # Octagonal inner plate (index 0 - concrete/dark metal)
        add_box(cx, cy, cz + 0.02, 0.70, 0.70, 0.015, 0)
        # Small handle center slit (index 2)
        add_box(cx, cy, cz + 0.025, 0.16, 0.04, 0.01, 2)

    # Phase 13: Exterior Electrical Breaker & Junction Cabinets
    electrical_cabinets = [
        (-150.0, -42.0), # Gym HVAC service wall
        (18.0, 185.0)    # Lab HVAC north wall
    ]
    for ex, ey in electrical_cabinets:
        ez = get_terrain_height(ex, ey)
        # Concrete pad (index 0)
        add_box(ex, ey, ez + 0.05, 1.0, 0.6, 0.1, 0)
        # Metal breaker box body (index 2 - metal)
        add_box(ex, ey, ez + 0.7, 0.8, 0.48, 1.2, 2)
        # Top angled rain cap (index 2)
        add_box(ex, ey, ez + 1.31, 0.86, 0.54, 0.04, 2)
        # Warning high-voltage plate (index 10)
        add_box(ex, ey - 0.25, ez + 0.9, 0.25, 0.01, 0.18, 10)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)      # 0
    obj.data.materials.append(mat_wood)          # 1
    obj.data.materials.append(mat_metal)         # 2
    obj.data.materials.append(mat_glass)         # 3
    obj.data.materials.append(mat_light)         # 4
    obj.data.materials.append(mat_neon_cyan)     # 5
    obj.data.materials.append(mat_lines)         # 6
    obj.data.materials.append(mat_tartan)        # 7
    obj.data.materials.append(mat_water)         # 8
    obj.data.materials.append(mat_greenery)      # 9
    obj.data.materials.append(mat_sakura_blossom)# 10
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj


def create_warmup_overpass(name, mat_concrete, mat_wood, mat_metal, mat_glass, mat_neon_cyan):
    verts = []
    faces = []
    face_mats = []
    
    def add_box(bx, by, bz, lx, ly, lz, mat_idx, rz=0.0):
        v_off = len(verts)
        cos_z, sin_z = math.cos(rz), math.sin(rz)
        for dx, dy, dz in [(-lx/2, -ly/2, -lz/2), (lx/2, -ly/2, -lz/2), (lx/2, ly/2, -lz/2), (-lx/2, ly/2, -lz/2),
                           (-lx/2, -ly/2, lz/2), (lx/2, -ly/2, lz/2), (lx/2, ly/2, lz/2), (-lx/2, ly/2, lz/2)]:
            rx = dx * cos_z - dy * sin_z
            ry = dx * sin_z + dy * cos_z
            verts.append((bx + rx, by + ry, bz + dz))
        faces.append((v_off + 0, v_off + 1, v_off + 5, v_off + 4))
        faces.append((v_off + 1, v_off + 2, v_off + 6, v_off + 5))
        faces.append((v_off + 2, v_off + 3, v_off + 7, v_off + 6))
        faces.append((v_off + 3, v_off + 0, v_off + 4, v_off + 7))
        faces.append((v_off + 0, v_off + 3, v_off + 2, v_off + 1))
        faces.append((v_off + 4, v_off + 5, v_off + 6, v_off + 7))
        for _ in range(6): face_mats.append(mat_idx)

    # Overpass deck parameters:
    # Width = 4.0m
    # Span from x = -150.0 to x = -255.0 (total length 105m)
    # 1. East Ramp: x from -150.0 to -170.0 (20m length). Height from 0.08 to 6.0m
    ramp_steps = 15
    for s in range(ramp_steps):
        t1 = s / ramp_steps
        t2 = (s + 1) / ramp_steps
        x1 = -150.0 - t1 * 20.0
        x2 = -150.0 - t2 * 20.0
        z1 = 0.08 + t1 * (6.0 - 0.08)
        z2 = 0.08 + t2 * (6.0 - 0.08)
        
        mx = (x1 + x2) / 2
        mz = (z1 + z2) / 2
        length = abs(x2 - x1)
        # Concrete ramp deck
        add_box(mx, 0.0, mz, length + 0.05, 4.0, 0.3, 0)
        # Metal handrails/balustrades
        add_box(mx, -1.95, mz + 0.75, length + 0.05, 0.1, 1.2, 2)
        add_box(mx, 1.95, mz + 0.75, length + 0.05, 0.1, 1.2, 2)
        # Neon lighting on rail top
        add_box(mx, -1.95, mz + 1.35, length + 0.05, 0.08, 0.08, 4)
        add_box(mx, 1.95, mz + 1.35, length + 0.05, 0.08, 0.08, 4)

    # 2. Main High Span: x from -170.0 to -235.0 (65m length). Height constant at 6.0m
    span_steps = 13
    for s in range(span_steps):
        x1 = -170.0 - s * 5.0
        x2 = -170.0 - (s + 1) * 5.0
        mx = (x1 + x2) / 2
        # Concrete deck
        add_box(mx, 0.0, 6.0, 5.05, 4.0, 0.3, 0)
        # Glass balustrade panels
        add_box(mx, -1.95, 6.75, 5.05, 0.05, 1.2, 3)
        add_box(mx, 1.95, 6.75, 5.05, 0.05, 1.2, 3)
        # Metal top handrail
        add_box(mx, -1.95, 7.35, 5.05, 0.1, 0.08, 2)
        add_box(mx, 1.95, 7.35, 5.05, 0.1, 0.08, 2)
        # Neon light strip
        add_box(mx, -1.95, 7.42, 5.05, 0.06, 0.06, 4)
        add_box(mx, 1.95, 7.42, 5.05, 0.06, 0.06, 4)

    # 3. West Ramp: x from -235.0 to -255.0 (20m length). Height from 6.0m to 0.08m
    for s in range(ramp_steps):
        t1 = s / ramp_steps
        t2 = (s + 1) / ramp_steps
        x1 = -235.0 - t1 * 20.0
        x2 = -235.0 - t2 * 20.0
        z1 = 6.0 - t1 * (6.0 - 0.08)
        z2 = 6.0 - t2 * (6.0 - 0.08)
        
        mx = (x1 + x2) / 2
        mz = (z1 + z2) / 2
        length = abs(x2 - x1)
        # Concrete ramp deck
        add_box(mx, 0.0, mz, length + 0.05, 4.0, 0.3, 0)
        # Metal handrails/balustrades
        add_box(mx, -1.95, mz + 0.75, length + 0.05, 0.1, 1.2, 2)
        add_box(mx, 1.95, mz + 0.75, length + 0.05, 0.1, 1.2, 2)
        # Neon lighting on rail top
        add_box(mx, -1.95, mz + 1.35, length + 0.05, 0.08, 0.08, 4)
        add_box(mx, 1.95, mz + 1.35, length + 0.05, 0.08, 0.08, 4)

    # 4. Support Pillars (safely outside the warmup track running oval)
    for px in [-170.0, -235.0]:
        pz = get_terrain_height(px, 0.0)
        for py in [-1.5, 1.5]:
            add_cylinder_between_points(verts, faces, face_mats, 0, (px, py, pz), (px, py, 5.85), 0.35, steps=6)

    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    
    obj.data.materials.append(mat_concrete)  # 0
    obj.data.materials.append(mat_wood)      # 1
    obj.data.materials.append(mat_metal)     # 2
    obj.data.materials.append(mat_glass)     # 3
    obj.data.materials.append(mat_neon_cyan) # 4
    
    for f_idx, mat_idx in enumerate(face_mats):
        mesh.polygons[f_idx].material_index = mat_idx
        
    return obj


def main():
    create_procedural_dog("CustomDog")
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    dog_fbx_path = "/Users/pavelnovosad/Desktop/Test/unity/Assets/Resources/Models/CustomDog.fbx"
    os.makedirs(os.path.dirname(dog_fbx_path), exist_ok=True)
    bpy.ops.export_scene.fbx(
        filepath=dog_fbx_path,
        use_selection=True,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options='FBX_SCALE_ALL',
        bake_space_transform=True,
        object_types={'MESH'},
        use_mesh_modifiers=True,
        mesh_smooth_type='FACE',
        use_subsurf=False,
        use_custom_props=False,
        add_leaf_bones=False,
        use_armature_deform_only=False,
        bake_anim=False,
        path_mode='AUTO',
        embed_textures=False,
        axis_forward='-Z',
        axis_up='Y'
    )
    print(f"Exported Dog FBX to: {dog_fbx_path}")
    
    clear_scene()
    
    mat_concrete = create_material("Stadium_Concrete", (0.58, 0.58, 0.58, 1.0), roughness=0.86)
    mat_lines = create_material("Stadium_Chalk_Line", (0.95, 0.95, 0.95, 1.0), roughness=0.9)
    mat_wood = create_material("Stadium_Wood", (0.68, 0.52, 0.38, 1.0), roughness=0.7)
    mat_metal = create_material("Stadium_Metal", (0.12, 0.12, 0.12, 1.0), roughness=0.58, metallic=0.7)
    mat_glass = create_material("Stadium_Glass", (0.7, 0.9, 0.95, 0.35), roughness=0.06, alpha=0.35)
    mat_light = create_material("Stadium_Light", (1.0, 1.0, 0.9, 1.0), roughness=0.1, emissive=5.0)
    mat_greenery = create_material("Stadium_Greenery", (0.22, 0.45, 0.18, 1.0), roughness=0.8)
    mat_blue = create_material("Stadium_Blue", (0.15, 0.42, 0.85, 1.0), roughness=0.5)
    mat_net = create_material("Stadium_Net", (0.3, 0.3, 0.3, 0.3), roughness=0.9, alpha=0.3)
    mat_sand = create_material("Stadium_Sand", (0.92, 0.90, 0.85, 1.0), roughness=0.92)
    mat_tartan = create_material("Stadium_Tartan", (0.63, 0.28, 0.22, 1.0), roughness=0.65)
    mat_water = create_material("Stadium_Water", (0.2, 0.5, 0.75, 0.6), roughness=0.05, alpha=0.6, emissive=0.5)
    mat_orange = create_material("Stadium_Orange", (0.95, 0.4, 0.0, 1.0), roughness=0.7)
    mat_navy = create_material("Stadium_Navy", (0.05, 0.1, 0.22, 1.0), roughness=0.7)
    
    mat_neon_cyan = create_material("Stadium_Neon_Cyan", (0.0, 0.9, 1.0, 1.0), roughness=0.1, emissive=5.0)
    mat_neon_red = create_material("Stadium_Neon_Red", (1.0, 0.0, 0.0, 1.0), roughness=0.1, emissive=5.0)
    mat_neon_green = create_material("Stadium_Neon_Green", (0.0, 1.0, 0.0, 1.0), roughness=0.1, emissive=5.0)
    mat_park_grass = create_material("Stadium_Park_Grass", (0.12, 0.42, 0.15, 1.0), roughness=0.85)
    mat_park_paving = create_material("Stadium_Park_Paving", (0.22, 0.22, 0.24, 1.0), roughness=0.7)
    mat_tree_trunk = create_material("Stadium_Tree_Trunk", (0.15, 0.1, 0.08, 1.0), roughness=0.9)
    mat_tree_crystal = create_material("Stadium_Tree_Crystal", (0.1, 0.85, 0.95, 0.4), roughness=0.08, alpha=0.4, emissive=1.0)
    mat_tree_core = create_material("Stadium_Tree_Core", (0.0, 1.0, 0.7, 1.0), roughness=0.1, emissive=6.0)
    
    # Custom statue & themed plant materials
    mat_white_marble = create_material("Stadium_Marble", (0.95, 0.95, 0.95, 1.0), roughness=0.15, metallic=0.1)
    mat_bronze = create_material("Stadium_Bronze", (0.55, 0.38, 0.22, 1.0), roughness=0.35, metallic=0.9)
    mat_gold_statue = create_material("Stadium_Gold_Statue", (0.95, 0.75, 0.22, 1.0), roughness=0.2, metallic=0.95, emissive=0.5)
    mat_sakura_trunk = create_material("Stadium_Sakura_Trunk", (0.28, 0.22, 0.18, 1.0), roughness=0.88)
    mat_sakura_blossom = create_material("Stadium_Sakura_Blossom", (0.95, 0.7, 0.8, 1.0), roughness=0.75)
    mat_bamboo = create_material("Stadium_Bamboo", (0.28, 0.58, 0.24, 1.0), roughness=0.6)
    mat_pine_canopy = create_material("Stadium_Pine_Canopy", (0.1, 0.26, 0.15, 1.0), roughness=0.85)
    
    create_material("Stadium_Seat_White", (0.88, 0.88, 0.88, 1.0), roughness=0.42)
    create_material("Stadium_Seat_GreenLight", (0.42, 0.68, 0.35, 1.0), roughness=0.42)
    create_material("Stadium_Seat_GreenDark", (0.18, 0.38, 0.18, 1.0), roughness=0.42)
    create_material("Stadium_Seat_Red", (0.48, 0.22, 0.18, 1.0), roughness=0.42)
    mat_red = create_material("Flower_Red", (0.9, 0.1, 0.1, 1.0), roughness=0.6)
    
    flag_colors = [
        (0.85, 0.15, 0.15, 1.0),
        (0.15, 0.35, 0.85, 1.0),
        (0.85, 0.75, 0.15, 1.0),
        (0.15, 0.65, 0.25, 1.0),
        (0.85, 0.85, 0.85, 1.0),
        (0.85, 0.45, 0.15, 1.0),
    ]
    flag_mats = [create_material(f"Stadium_Flag_{i}", c, roughness=0.6) for i, c in enumerate(flag_colors)]
    
    bowl_lower = create_tier_concrete("Bowl_Lower", 53.0, 96.0, 60.0, 103.0, 0.5, 7.5, 15, mat_concrete)
    bowl_middle = create_tier_concrete("Bowl_Middle", 62.0, 105.0, 69.0, 112.0, 7.5, 14.5, 12, mat_concrete)
    bowl_upper = create_tier_concrete("Bowl_Upper", 71.0, 114.0, 81.0, 124.0, 14.5, 22.5, 18, mat_concrete)
    
    carve_vomitories(bowl_lower, 8, 56.5, 99.5, 0.5, width=2.4, height=2.2, length=12.0)
    carve_vomitories(bowl_middle, 12, 65.5, 108.5, 7.5, width=2.4, height=2.2, length=12.0)
    carve_vomitories(bowl_upper, 16, 76.0, 119.0, 14.5, width=2.4, height=2.2, length=16.0)
    
    generate_seats("Lower", 53.0, 96.0, 60.0, 103.0, 0.5, 7.5, 15)
    generate_seats("Middle", 62.0, 105.0, 69.0, 112.0, 7.5, 14.5, 12)
    generate_seats("Upper", 71.0, 114.0, 81.0, 124.0, 14.5, 22.5, 18)
    
    create_vip_boxes("VIP_Luxury_Suites", 60.2, 103.2, 61.8, 104.8, z_floor=7.5, z_ceil=8.5, N_suites=24, material_concrete=mat_concrete, material_glass=mat_glass, material_metal=mat_metal)
    
    create_jumbotrons("LED_Jumbotrons", 119.0, 23.5, 18.0, 10.0, 1.0, mat_metal, mat_light, material_blue=mat_blue, material_orange=mat_orange, material_white=mat_lines)
    
    create_led_ribbon("LED_Ribbon_Tier2", 61.95, 104.95, 7.55, 0.75, mat_light, mat_metal)
    create_led_ribbon("LED_Ribbon_Tier3", 70.95, 113.95, 14.55, 0.75, mat_light, mat_metal)
    
    create_walkway("Walkway_1", 61.0, 104.0, 7.5, 2.0, 0.25, mat_concrete)
    create_walkway("Walkway_2", 70.0, 113.0, 14.5, 2.0, 0.25, mat_concrete)
    create_walkway("Walkway_3", 81.5, 124.5, 22.5, 2.5, 0.30, mat_concrete)
    
    create_futuristic_columns("Facade_Pillars", 72, 82.5, 125.5, 0.0, 24.5, 0.45, 0.9, mat_concrete, mat_metal, mat_neon_cyan)
    
    create_futuristic_panels("Panels_Tier1", 61.9, 104.9, 7.75, 2.5, mat_glass, mat_metal, mat_neon_cyan)
    create_futuristic_panels("Panels_Tier2", 70.9, 113.9, 14.75, 3.0, mat_glass, mat_metal, mat_neon_cyan)
    create_futuristic_panels("Panels_Tier3", 82.6, 125.6, 22.80, 2.0, mat_glass, mat_metal, mat_neon_cyan)
    
    create_greenery("Walkway_Plants_Tier1", 61.0, 104.0, 7.75, thickness=2.0, height=0.4, count=120, material=mat_greenery)
    create_greenery("Walkway_Plants_Tier2", 70.0, 113.0, 14.75, thickness=2.0, height=0.4, count=150, material=mat_greenery)
    create_greenery("Walkway_Plants_Tier3", 81.5, 124.5, 22.80, thickness=2.5, height=0.5, count=180, material=mat_greenery)
    
    create_roof_trusses("Roof_Trusses", 72, 83.0, 126.0, 30.0, 58.0, 101.0, 26.5, truss_w=0.22, truss_depth=11.0, material=mat_wood)
    
    rx_purlins = [62.0, 68.0, 74.0, 80.0]
    ry_purlins = [105.0, 111.0, 117.0, 123.0]
    create_purlins("Roof_Purlins", 72, rx_purlins, ry_purlins, 27.0, 29.5, width=0.15, height=0.15, material=mat_wood)
    
    create_roof_canopy("Roof_Glass_Canopy", 58.0, 101.0, 26.6, 83.0, 126.0, 30.1, 0.05, mat_glass, steps=128)
    
    create_catwalks_and_speakers("Roof_Catwalks", rx=61.5, ry=104.5, z=26.3, material_metal=mat_metal, material_speaker=mat_metal)
    
    create_flags("National_Flags", 48, 58.2, 101.2, 26.0, height=0.8, width=1.3, flag_materials=flag_mats)
    create_floodlights("Floodlights", 48, 57.9, 100.9, 42.0)
    mat_infield_grass = create_material("Stadium_Infield_Grass", (0.12, 0.42, 0.15, 1.0), roughness=0.85)
    mat_lines = create_material("Stadium_Chalk_Line", (0.95, 0.95, 0.95, 1.0), roughness=0.9)
    mat_curb = create_material("Stadium_Curb_Plastic", (0.9, 0.9, 0.9, 1.0), roughness=0.2)
    mat_led_g = create_material("Wavelight_Green", (0.0, 1.0, 0.0, 1.0), roughness=0.1, emissive=6.0)
    mat_led_r = create_material("Wavelight_Red", (1.0, 0.0, 0.0, 1.0), roughness=0.1, emissive=6.0)
    mat_led_b = create_material("Wavelight_Blue", (0.0, 0.6, 1.0, 1.0), roughness=0.1, emissive=6.0)
    
    create_running_track_and_infield("Stadium_Track_Infield", mat_tartan, mat_infield_grass, mat_lines, mat_curb, mat_led_g, mat_led_r, mat_led_b, water_jump_x=0.0, water_jump_y=73.195)
    
    create_trackside_equipment(mat_blue, mat_metal, mat_net, hj_x=18.0, hj_y=-50.0, cage_x=-15.0, cage_y=-55.0)
    
    create_victory_podium("Victory_Podium", x=10.0, y=0.0, z=0.1, material_metal=mat_metal, material_wood=mat_wood, material_blue=mat_blue)
    
    create_pole_vault("Pole_Vault", x=24.0, y=46.0, z=0.05, material_blue=mat_blue, material_metal=mat_metal, rz=-math.pi/2)
    
    create_long_jump("Long_Jump", x=-50.5, y_start=-42.0, y_end=42.0, z=0.052, material_sand=mat_sand, material_concrete=mat_tartan, material_blue=mat_blue)
    
    create_steeplechase_jump("Steeplechase_Water_Jump", x=0.0, y=73.195, z=0.05, material_water=mat_water, material_wood=mat_wood, material_metal=mat_metal)
    
    create_entrance_portal("Entrance_LED_Portal", x=0.0, y=96.0, z=0.5, material_concrete=mat_concrete, material_metal=mat_metal, material_light=mat_light, material_red_light=mat_led_r, material_blue=mat_blue, material_orange=mat_orange)
    
    create_rail_camera("Trackside_Rail_Camera", x=-36.0, y_start=-42.0, y_end=42.0, z=0.05, material_metal=mat_metal)
    
    jibs = [(-35.0, 40.0, 0.1), (35.0, -40.0, 0.1)]
    create_camera_cranes("Broadcast_Jibs", jibs=jibs, material_metal=mat_metal)
    
    mics = [(-36.0, 35.0, 0.1), (-36.0, -35.0, 0.1), (-36.0, 0.0, 0.1), (36.0, 28.0, 0.1), (36.0, -28.0, 0.1)]
    create_microphones("Trackside_Microphones", mic_list=mics, material_metal=mat_metal)
    
    create_spectator_banners("Spectator_Banners", flag_materials=flag_mats, count=24)
    
    create_safety_railings("Walkway_Railings_Tier1", 61.05, 104.05, 7.5, height=0.9, material=mat_metal, steps=96)
    create_safety_railings("Walkway_Railings_Tier2", 70.05, 113.05, 14.5, height=0.9, material=mat_metal, steps=120)
    create_safety_railings("Walkway_Railings_Tier3", 81.55, 124.55, 22.5, height=0.9, material=mat_metal, steps=144)
    
    stations = [(25.0, 38.0, 0.1), (25.0, -38.0, 0.1), (-25.0, 38.0, 0.1)]
    create_official_stations("Official_Stations", stations, material_wood=mat_wood, material_metal=mat_metal, material_fabric=mat_blue)
    
    carts = [(28.0, 35.0, 0.1), (28.0, -35.0, 0.1)]
    create_equipment_carts("Equipment_Carts", carts, material_metal=mat_metal, material_wood=mat_wood, material_blue=mat_blue)
    
    create_wind_gauge("Wind_Gauge", x=-53.2, y=10.0, z=0.05, material_metal=mat_metal, material_blue=mat_blue)
    
    # Premium Visual Upgrades
    create_finish_line_system("Finish_Line_Timing_Gate", mat_metal, mat_light)
    create_long_jump_accessories("Long_Jump_Accessories", -50.5, -42.0, 42.0, 0.052, mat_metal, mat_wood, mat_light)
    create_javelin_accessories("Javelin_Equipment_Rack", (-10.0, 62.0), mat_metal, mat_wood, mat_blue)
    create_team_dugouts("Team_Dugout_Benches", 26.0, 0.0, 0.05, mat_metal, mat_wood, mat_blue)
    create_broadcast_drones("Broadcast_Camera_Drones", [(-20.0, -10.0, 15.0), (20.0, 30.0, 22.0), (0.0, -80.0, 18.0)], mat_metal, mat_light)
    create_media_boxes("Press_Commentary_Boxes", 69.5, 112.5, 14.5, mat_metal, mat_wood, mat_glass, mat_light)
    create_shot_put_accessories("ShotPut_Accessories", (-22.0, 44.0), mat_metal, mat_blue)
    create_starting_blocks("Starting_Blocks_100m", 57.805, mat_metal, mat_blue)
    create_trackside_hurdles("Trackside_Hurdles_Lanes", mat_metal, mat_wood)
    create_led_advertising_boards("LED_Sponsor_Boards", mat_metal, mat_light, material_blue=mat_blue, material_orange=mat_orange, material_red=mat_red)
    create_medical_and_coaching_stations("Medical_and_Coaching_Zones", mat_metal, mat_wood, mat_blue, mat_light)
    create_sector_distance_boards("Sector_Distance_Boards", mat_metal, mat_light, mat_red)
    create_track_lane_numbers("Track_Lane_Numbers", mat_lines)
    create_tv_cameras("Trackside_TV_Cameras", mat_metal, mat_light)
    create_skycam_system("Broadcast_Skycam", mat_metal, mat_light)
    mat_skin = bpy.data.materials.get("Stadium_Skin")
    if not mat_skin:
        mat_skin = create_material("Stadium_Skin", (0.92, 0.76, 0.65, 1.0), roughness=0.8)
    create_field_staff("Field_Staff_And_Security", mat_metal, mat_blue, mat_red, mat_orange, mat_concrete, mat_skin)
    
    markers = [
        (0.0, -25.0, 0.1, 0.0), (0.0, -15.0, 0.1, 0.0), (0.0, -5.0, 0.1, 0.0), (0.0, 5.0, 0.1, 0.0),
        (-7.0, -46.3, 0.1, 1.0), (-2.0, -37.7, 0.1, 1.0)
    ]
    create_distance_markers("Distance_Markers", markers, material_metal=mat_metal, material_light=mat_light)
    
    create_ground_lights("Ground_Lights", count=32, radius_x=36.4, radius_y=78.595, z=0.05, material_metal=mat_metal, material_light=mat_light)
    
    jets = [
        (-2.2, 95.8, 0.1), (2.2, 95.8, 0.1),
        (6.0, 95.8, 0.1), (-6.0, 95.8, 0.1)
    ]
    create_pyro_jets("Pyrotechnic_Jets", jets, mat_metal, mat_light)
    
    create_exterior_plaza("Exterior_Plaza", 85.0, 128.0, 105.0, 148.0, 0.0, 0.1, mat_concrete, mat_metal)
    create_reflecting_pools("Reflecting_Pools", mat_concrete, mat_water, mat_metal, mat_light)
    
    create_ticketing_booths("Ticketing_Plazas", mat_concrete, mat_glass, mat_metal)
    
    create_external_stairs("External_Stairs", mat_concrete, mat_wood, mat_metal, mat_glass, mat_neon_cyan)
    
    create_magnetic_stabilizers("Magnetic_Stabilizers", mat_metal, mat_neon_cyan)
    
    create_flagpoles("Flagpole_Promenades", mat_metal, flag_mats)
    
    create_plaza_greenery("Plaza_Greenery_Planters", mat_concrete, mat_greenery)
    
    create_exterior_lighting("Exterior_Lighting", mat_light)
    
    create_security_fence("Security_Boundary_Fence", mat_concrete, mat_metal)
    
    create_plaza_paths("Plaza_Access_Paths", mat_concrete, mat_metal)
    
    create_stadium_gates("Stadium_Monumental_Gates", mat_concrete, mat_metal, mat_light)
    
    create_inner_concourse("Inner_Concourse", mat_concrete, mat_wood, mat_metal)
    
    create_wayfinding_signage("Plaza_Wayfinding_Signage", mat_concrete, mat_metal, mat_light)
    
    create_park_landscape("Park_Landscape", 105.0, 148.0, 300.0, 343.0, 0.0, 0.1, mat_park_grass)
    
    # New themed upgrades
    create_themed_park_paths("Park_Paths", mat_park_paving)
    
    create_themed_trees_and_vegetation("Park_Botanical_Trees", mat_tree_trunk, mat_tree_core, mat_tree_crystal, mat_greenery, mat_sakura_trunk, mat_sakura_blossom, mat_bamboo, mat_pine_canopy)
    
    create_park_ponds_and_bridges("Park_Ponds_and_Bridges", mat_concrete, mat_water, mat_metal, mat_wood, mat_concrete)
    
    # River and Bridges
    create_river_water("Park_River_Water", mat_water)
    create_river_bridges("Park_River_Bridges", mat_concrete, mat_wood, mat_metal)
    create_river_rocks("Park_River_Rocks", mat_concrete)
    create_river_flora("Park_River_Flora", mat_greenery, mat_water)
    create_monorail_station("Monorail_Station", mat_concrete, mat_metal, mat_glass, mat_light)
    create_monorail_train("Monorail_Train", mat_metal, mat_glass, mat_light)
    create_warmup_stadium_props("Warmup_Stadium_Props", mat_metal, mat_concrete, mat_tartan, mat_lines)
    create_park_kiosks("Park_Holo_Kiosks", mat_metal, mat_concrete, mat_light, mat_neon_cyan)
    create_solar_benches("Park_Solar_Benches", mat_concrete, mat_metal, mat_wood, mat_neon_cyan)
    create_pathway_lighting("Pathway_Lighting", mat_metal, mat_neon_cyan, mat_blue, mat_orange, mat_navy)
    create_lab_drone("Lab_Cargo_Drone", mat_metal, mat_glass, mat_neon_cyan)
    create_shop_sign("RunCyra_Holo_Sign", mat_metal, mat_neon_cyan)
    create_river_pier("River_Kayak_Pier", mat_wood, mat_metal, mat_concrete, mat_water)
    create_stadium_detailing("Stadium_Fine_Details", mat_metal, mat_light, mat_concrete, mat_tartan, mat_wood, mat_lines)
    create_interactive_map_board("Interactive_Map_Board", mat_metal, mat_concrete, mat_light, mat_neon_cyan)
    create_scenic_overlook("Scenic_Overlook_SW", mat_concrete, mat_wood, mat_metal, mat_glass, mat_light)
    create_river_weir("River_Weir_South", mat_concrete, mat_water, mat_light)
    create_park_amenities("Park_Vending_and_Bins", mat_metal, mat_concrete, mat_light, mat_neon_cyan)
    
    create_classical_and_animal_statues("Park_Statues", mat_concrete, mat_white_marble, mat_bronze, mat_gold_statue)

    # Surroundings Expansion & Premium Upgrades
    create_mowing_stripes("Mowing_Stripes", mat_greenery)
    create_field_sprinklers("Field_Sprinklers", mat_metal)
    create_holographic_hud("Holographic_HUD", mat_neon_cyan, mat_light)
    create_warmup_track("Warmup_Track", mat_tartan, mat_lines)
    create_broadcast_hub("Broadcast_Hub", mat_metal, mat_light, mat_blue)
    create_fanzone("Fanzone_Live_Site", mat_concrete, mat_metal, mat_light, mat_wood, mat_blue, mat_orange)
    create_helipad("VIP_Helipad", mat_concrete, mat_lines, mat_led_g)
    create_ev_hub("EV_Charging_Hub", mat_concrete, mat_led_g, mat_metal)
    create_monorail_system("Monorail_System", mat_concrete, mat_metal, mat_glass, mat_neon_cyan, mat_neon_red, mat_neon_green)
    create_sakura_avenues("Sakura_Avenues", mat_sakura_trunk, mat_sakura_blossom)
    
    # Create new landmarks in the expanded park
    create_warmup_stadium("Warmup_Stadium", -180.0, 0.0, mat_tartan, mat_greenery, mat_lines, mat_concrete, mat_metal, mat_red, mat_lines, mat_light)
    create_training_ramp("Training_Ramp", mat_tartan, mat_concrete, mat_metal, mat_lines)
    create_calisthenics_gym("Calisthenics_Gym", mat_tartan, mat_metal, mat_neon_cyan)
    create_park_outdoor_gym("Park_Outdoor_Gym", mat_tartan, mat_metal, mat_wood, mat_light, mat_neon_cyan)
    create_micro_detailing("Park_Micro_Detailing", mat_metal, mat_concrete, mat_light, mat_wood, mat_tartan, mat_greenery)
    create_physio_recovery_zone("Recovery_Zone", mat_concrete, mat_wood, mat_metal, mat_water)
    create_recovery_juice_bar("Juice_Bar", mat_wood, mat_metal, mat_concrete, mat_light)
    create_futuristic_laboratory("Performance_Science_Center", 0.0, 200.0, mat_concrete, mat_glass, mat_metal, mat_neon_cyan, mat_light)
    create_futuristic_shop("RunCyra_Flagship_Store", 180.0, 0.0, mat_concrete, mat_glass, mat_metal, mat_white_marble, mat_gold_statue, mat_light, mat_neon_cyan, mat_wood, mat_water)
    
    # Phase 16 Premium Realism details
    create_river_embankments("River_Embankments", mat_concrete, mat_concrete, mat_wood, mat_metal)
    create_monorail_interior_and_depot("Monorail_Interior_And_Depot", mat_concrete, mat_metal, mat_glass, mat_light, mat_wood, mat_orange)
    create_cafe_and_streetlamps("Cafe_And_Streetlamps", mat_concrete, mat_wood, mat_metal, mat_light, mat_neon_cyan)
    create_holograms_and_utilities("Holograms_And_Utilities", mat_metal, mat_glass, mat_neon_cyan, mat_concrete)
    create_climbing_and_obstacles("Climbing_And_Obstacles", mat_concrete, mat_tartan, mat_wood, mat_metal)
    create_sector_markings_and_gates("Sector_Markings_And_Gates", mat_neon_cyan, mat_concrete, mat_metal)
    
    create_park_fountains("Park_Fountains", mat_concrete, mat_water, mat_metal, mat_neon_cyan)
    create_premium_realism_details("Premium_Realism_Details", mat_concrete, mat_wood, mat_metal, mat_glass, mat_light, mat_neon_cyan, mat_lines, mat_tartan, mat_water, mat_greenery, mat_sakura_blossom)
    create_warmup_overpass("Warmup_Overpass", mat_concrete, mat_wood, mat_metal, mat_glass, mat_neon_cyan)

    # 1. Grand South Entrance Gate
    create_grand_south_gate("Grand_South_Gate", mat_concrete, mat_glass, mat_metal, mat_wood, mat_light, mat_neon_cyan)
    
    # 2. Park Benches and Amenities
    create_park_benches_and_amenities("Park_Benches_and_Amenities", mat_concrete, mat_wood, mat_metal, mat_light, mat_park_paving)
    
    # 3. Realistic Grass Tufts and Wildflowers details
    mat_flower_white = create_material("Flower_White", (0.95, 0.95, 0.95, 1.0), roughness=0.6)
    mat_flower_red = create_material("Flower_Red", (0.9, 0.1, 0.1, 1.0), roughness=0.6)
    mat_flower_yellow = create_material("Flower_Yellow", (0.95, 0.85, 0.1, 1.0), roughness=0.6)
    create_realistic_grass_and_details("Park_Grass_Details", mat_greenery, mat_flower_white, mat_flower_red, mat_flower_yellow)
    create_small_ground_plants("Park_Micro_Greenery", mat_greenery, mat_flower_white, mat_flower_red, mat_flower_yellow)
    
    # 4. Shader Node Procedural Detailing (Pavement & Grass & Premium Materials)
    add_procedural_detailing(mat_park_paving, 'paving')
    add_procedural_detailing(mat_park_grass, 'grass')
    add_procedural_detailing(mat_concrete, 'concrete')
    add_procedural_detailing(mat_wood, 'wood')
    add_procedural_detailing(mat_white_marble, 'white_marble')
    add_procedural_detailing(mat_gold_statue, 'gold')
    add_procedural_detailing(mat_water, 'water')
    add_procedural_detailing(mat_neon_cyan, 'neon_cyan')
    
    # 5. Recreate Viewport cameras for verification
    def add_camera_look_at(name, location, target_loc):
        cam_data = bpy.data.cameras.new(name + "_Data")
        cam_obj = bpy.data.objects.new(name, cam_data)
        bpy.context.collection.objects.link(cam_obj)
        cam_obj.location = location
        
        empty_obj = bpy.data.objects.new(name + "_Target", None)
        bpy.context.collection.objects.link(empty_obj)
        empty_obj.location = target_loc
        
        constraint = cam_obj.constraints.new(type='TRACK_TO')
        constraint.target = empty_obj
        constraint.track_axis = 'TRACK_NEGATIVE_Z'
        constraint.up_axis = 'UP_Y'
        return cam_obj

    add_camera_look_at("Cam_Interior", (0.0, -170.0, 75.0), (0.0, 0.0, 0.0))
    add_camera_look_at("Cam_Steeplechase", (-15.0, 60.0, 4.0), (0.0, 73.195, 0.05))
    add_camera_look_at("Cam_Pacing", (31.5, -5.0, 1.2), (36.5, -5.0, 0.05))
    add_camera_look_at("Cam_Discus", (-30.0, -75.0, 3.5), (-15.0, -55.0, 1.2))
    add_camera_look_at("Cam_Warmup_Stadium", (-215.0, -35.0, 16.0), (-180.0, 0.0, 1.5))
    add_camera_look_at("Cam_Laboratory", (-22.0, 172.0, 8.0), (0.0, 200.0, 4.5))
    add_camera_look_at("Cam_Shop", (152.0, -22.0, 8.0), (180.0, 0.0, 3.2))
    add_camera_look_at("Cam_Training_Ramp", (-205.0, -55.0, 6.0), (-225.0, 0.0, 1.75))
    add_camera_look_at("Cam_Calisthenics_Recovery", (-175.0, -65.0, 5.0), (-150.0, -50.0, 1.2))
    add_camera_look_at("Cam_Recovery_Zone", (-175.0, 65.0, 5.0), (-150.0, 50.0, 1.2))

    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    
    blend_path = "/Users/pavelnovosad/Desktop/Test/assets/models/tokyo_stadium.blend"
    os.makedirs(os.path.dirname(blend_path), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved Blender file to: {blend_path}")
    
    fbx_path = "/Users/pavelnovosad/Desktop/Test/unity/Assets/Resources/Models/CustomStadium.fbx"
    os.makedirs(os.path.dirname(fbx_path), exist_ok=True)
    
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=False,
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options='FBX_SCALE_ALL',
        bake_space_transform=True,
        object_types={'MESH'},
        use_mesh_modifiers=True,
        mesh_smooth_type='FACE',
        use_subsurf=False,
        use_custom_props=False,
        add_leaf_bones=False,
        use_armature_deform_only=False,
        bake_anim=False,
        path_mode='AUTO',
        embed_textures=False,
        axis_forward='-Z',
        axis_up='Y'
    )
    print(f"Exported FBX to: {fbx_path}")

if __name__ == "__main__":
    main()


