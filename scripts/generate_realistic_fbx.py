import bpy
import math
import os

output_dir_fbx = os.path.abspath("FBX/Custom_Models")
output_dir_unity = os.path.abspath("unity/Assets/Resources/Models/Environment")
os.makedirs(output_dir_fbx, exist_ok=True)
os.makedirs(output_dir_unity, exist_ok=True)

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def export_model(name):
    bpy.ops.object.select_all(action="SELECT")
    fbx_path1 = os.path.join(output_dir_fbx, f"{name}.fbx")
    fbx_path2 = os.path.join(output_dir_unity, f"{name}.fbx")
    bpy.ops.export_scene.fbx(
        filepath=fbx_path1,
        use_selection=True,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=True,
        axis_forward="-Z",
        axis_up="Y"
    )
    bpy.ops.export_scene.fbx(
        filepath=fbx_path2,
        use_selection=True,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        bake_space_transform=True,
        axis_forward="-Z",
        axis_up="Y"
    )
    print(f"Exported High-Detail {name}")

def add_material(obj, mat_name, color=(0.8, 0.8, 0.8, 1.0), roughness=0.5, metallic=0.0, emission_color=(0,0,0,1.0), emission_strength=0.0):
    mat = bpy.data.materials.new(name=mat_name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Emission Color" in bsdf.inputs and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = emission_color
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)
    return mat

def create_starting_blocks():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.035, 0))
    spine = bpy.context.active_object
    spine.scale = (0.09, 0.05, 0.96)
    add_material(spine, "Mat_CastAluminum", (0.75, 0.77, 0.8, 1.0), 0.3, 0.85)

    for i in range(16):
        z_pos = -0.42 + i * 0.055
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.062, z_pos))
        notch = bpy.context.active_object
        notch.scale = (0.075, 0.008, 0.015)
        add_material(notch, "Mat_CNCNotchDark", (0.3, 0.32, 0.35, 1.0), 0.4, 0.7)

    for z_end in [-0.48, 0.48]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.02, z_end))
        plate = bpy.context.active_object
        plate.scale = (0.22, 0.02, 0.08)
        add_material(plate, "Mat_SteelAnchorPlate", (0.2, 0.22, 0.25, 1.0), 0.25, 0.9)
        for sx in [-0.08, 0.08]:
            bpy.ops.mesh.primitive_cone_add(radius1=0.008, depth=0.04, location=(sx, -0.01, z_end))
            pin = bpy.context.active_object
            add_material(pin, "Mat_SpikePinChrome", (0.9, 0.9, 0.95, 1.0), 0.1, 0.95)

    for side, x_offset, z_pos, angle_deg in [("Left", -0.16, -0.12, 48), ("Right", 0.16, 0.15, 62)]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_offset * 0.5, 0.055, z_pos))
        bracket = bpy.context.active_object
        bracket.scale = (0.11, 0.045, 0.16)
        add_material(bracket, "Mat_PedalSliderBracket", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_offset, 0.14, z_pos))
        pedal = bpy.context.active_object
        pedal.scale = (0.14, 0.03, 0.24)
        pedal.rotation_euler = (math.radians(-angle_deg), 0, 0)
        add_material(pedal, "Mat_PedalBackingPlate", (0.8, 0.12, 0.15, 1.0), 0.3, 0.4)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_offset, 0.148, z_pos))
        rubber = bpy.context.active_object
        rubber.scale = (0.125, 0.015, 0.22)
        rubber.rotation_euler = (math.radians(-angle_deg), 0, 0)
        add_material(rubber, "Mat_TartanRubberBlack", (0.1, 0.1, 0.12, 1.0), 0.85, 0.0)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.012, depth=0.08, location=(x_offset * 1.3, 0.12, z_pos))
        lever = bpy.context.active_object
        lever.rotation_euler = (0, 0, math.radians(45))
        add_material(lever, "Mat_QuickReleaseGold", (0.95, 0.75, 0.1, 1.0), 0.2, 0.8)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.08, -0.49))
    elec_box = bpy.context.active_object
    elec_box.scale = (0.14, 0.07, 0.12)
    add_material(elec_box, "Mat_SensorBoxElectronics", (0.08, 0.09, 0.1, 1.0), 0.2, 0.3)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.035, depth=0.01, location=(0, 0.08, -0.55))
    speaker = bpy.context.active_object
    speaker.rotation_euler = (math.radians(90), 0, 0)
    add_material(speaker, "Mat_SpeakerGrilleMesh", (0.25, 0.25, 0.28, 1.0), 0.3, 0.8)

    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.008, location=(0.045, 0.10, -0.55))
    led = bpy.context.active_object
    add_material(led, "Mat_StatusLEDGreen", (0.1, 1.0, 0.2, 1.0), 0.1, 0.0, (0.1, 1.0, 0.2, 1.0), 4.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.007, depth=0.45, location=(0, 0.03, -0.72))
    cable = bpy.context.active_object
    cable.rotation_euler = (math.radians(90), 0, 0)
    add_material(cable, "Mat_RubberCableSheath", (0.15, 0.45, 0.85, 1.0), 0.7, 0.0)

    export_model("MOD_Starting_Blocks_Electronic")

def create_timing_laser_anemometer():
    reset_scene()
    bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=0.08, location=(0, 1.15, 0))
    collar = bpy.context.active_object
    add_material(collar, "Mat_AnodizedCollar", (0.15, 0.16, 0.18, 1.0), 0.25, 0.8)

    for i in range(3):
        angle = i * (2 * math.pi / 3)
        lx = math.sin(angle) * 0.32
        lz = math.cos(angle) * 0.32
        bpy.ops.mesh.primitive_cylinder_add(radius=0.022, depth=1.2, location=(lx, 0.58, lz))
        leg = bpy.context.active_object
        leg.rotation_euler = (math.cos(angle) * 0.28, 0, -math.sin(angle) * 0.28)
        add_material(leg, "Mat_CarbonFiberLegs", (0.12, 0.12, 0.14, 1.0), 0.35, 0.4)
        
        bpy.ops.mesh.primitive_cylinder_add(radius=0.035, depth=0.04, location=(lx * 1.7, 0.02, lz * 1.7))
        foot = bpy.context.active_object
        add_material(foot, "Mat_RubberFoot", (0.08, 0.08, 0.08, 1.0), 0.8, 0.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.03, depth=0.75, location=(0, 1.45, 0))
    mast = bpy.context.active_object
    add_material(mast, "Mat_SilverMast", (0.85, 0.87, 0.9, 1.0), 0.2, 0.9)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.018, depth=0.25, location=(0, 1.95, 0))
    anemo_stem = bpy.context.active_object
    add_material(anemo_stem, "Mat_BrassSpindle", (0.85, 0.72, 0.2, 1.0), 0.2, 0.8)

    for i in range(3):
        ang = i * (2 * math.pi / 3)
        rx = math.sin(ang) * 0.12
        rz = math.cos(ang) * 0.12
        bpy.ops.mesh.primitive_cylinder_add(radius=0.005, depth=0.12, location=(rx * 0.5, 2.05, rz * 0.5))
        rod = bpy.context.active_object
        rod.rotation_euler = (0, -ang, math.radians(90))
        add_material(rod, "Mat_AnemoRod", (0.2, 0.2, 0.2, 1.0), 0.3, 0.7)

        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.032, location=(rx, 2.05, rz))
        cup = bpy.context.active_object
        add_material(cup, "Mat_AnemoCupYellow", (0.95, 0.8, 0.1, 1.0), 0.3, 0.1)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.35, 0.12))
    laser_box = bpy.context.active_object
    laser_box.scale = (0.16, 0.14, 0.22)
    add_material(laser_box, "Mat_LaserOpticsChassis", (0.12, 0.14, 0.16, 1.0), 0.2, 0.6)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.045, depth=0.04, location=(0, 1.35, 0.24))
    lens = bpy.context.active_object
    lens.rotation_euler = (math.radians(90), 0, 0)
    add_material(lens, "Mat_InfraredLensRuby", (0.85, 0.05, 0.1, 1.0), 0.05, 0.95)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.62, 0))
    display_frame = bpy.context.active_object
    display_frame.scale = (0.58, 0.24, 0.12)
    add_material(display_frame, "Mat_ScoreboardBezel", (0.1, 0.1, 0.12, 1.0), 0.3, 0.4)

    for side_z in [-0.065, 0.065]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.62, side_z))
        screen = bpy.context.active_object
        screen.scale = (0.52, 0.18, 0.01)
        add_material(screen, "Mat_LEDMatrixDigits", (1.0, 0.6, 0.05, 1.0), 0.1, 0.0, (1.0, 0.6, 0.05, 1.0), 3.5)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.35, 0))
    batt = bpy.context.active_object
    batt.scale = (0.22, 0.18, 0.18)
    add_material(batt, "Mat_PelicanBatteryBox", (0.85, 0.45, 0.05, 1.0), 0.4, 0.1)

    export_model("MOD_Timing_Laser_Anemometer")

def create_high_jump_mat():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.04, 0))
    pallet = bpy.context.active_object
    pallet.scale = (6.2, 0.08, 4.2)
    add_material(pallet, "Mat_HighJumpPalletGrid", (0.2, 0.22, 0.25, 1.0), 0.5, 0.6)

    for i in range(3):
        x_m = -1.95 + i * 1.95
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_m, 0.42, 0))
        foam = bpy.context.active_object
        foam.scale = (1.9, 0.68, 3.9)
        add_material(foam, "Mat_OlympicVinylBlue", (0.05, 0.32, 0.72, 1.0), 0.4, 0.05)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.79, 0))
    toppad = bpy.context.active_object
    toppad.scale = (5.95, 0.08, 3.95)
    add_material(toppad, "Mat_SpikeMeshYellow", (0.95, 0.82, 0.12, 1.0), 0.7, 0.0)

    for x_stand in [-3.15, 3.15]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_stand, 0.06, 1.2))
        base = bpy.context.active_object
        base.scale = (0.45, 0.12, 0.75)
        add_material(base, "Mat_CastIronBaseGrey", (0.25, 0.26, 0.28, 1.0), 0.3, 0.8)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.042, depth=2.7, location=(x_stand, 1.45, 1.2))
        col = bpy.context.active_object
        add_material(col, "Mat_UprightRulerSilver", (0.88, 0.9, 0.92, 1.0), 0.15, 0.9)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x_stand * 0.97, 2.15, 1.2))
        arm = bpy.context.active_object
        arm.scale = (0.12, 0.05, 0.14)
        add_material(arm, "Mat_KnobRed", (0.9, 0.1, 0.1, 1.0), 0.2, 0.2)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.016, depth=6.3, location=(0, 2.2, 1.2))
    bar = bpy.context.active_object
    bar.rotation_euler = (0, 0, math.radians(90))
    add_material(bar, "Mat_FiberglassCrossbar", (0.95, 0.95, 0.95, 1.0), 0.2, 0.1)

    export_model("MOD_HighJump_Mat_Olympic")

def create_victory_podium():
    reset_scene()
    steps = [
        ("Step1_Gold", 0.0, 0.75, 1.2, (0.95, 0.78, 0.12, 1.0), "1"),
        ("Step2_Silver", -1.25, 0.55, 1.1, (0.82, 0.85, 0.88, 1.0), "2"),
        ("Step3_Bronze", 1.25, 0.40, 1.0, (0.8, 0.5, 0.25, 1.0), "3"),
    ]
    for name, x, h, w, color, num in steps:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, h * 0.5, 0))
        block = bpy.context.active_object
        block.scale = (w, h, 1.2)
        add_material(block, f"Mat_{name}_Body", (0.92, 0.94, 0.96, 1.0), 0.25, 0.1)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, h + 0.015, 0))
        top = bpy.context.active_object
        top.scale = (w * 0.96, 0.03, 1.15)
        add_material(top, f"Mat_{name}_Tread", (0.2, 0.22, 0.25, 1.0), 0.4, 0.8)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, h * 0.5, 0.61))
        fascia = bpy.context.active_object
        fascia.scale = (w * 0.85, h * 0.75, 0.02)
        add_material(fascia, f"Mat_{name}_MedalMetallic", color, 0.2, 0.85)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.18, depth=0.04, location=(x, h * 0.5, 0.63))
        badge = bpy.context.active_object
        badge.rotation_euler = (math.radians(90), 0, 0)
        add_material(badge, f"Mat_{name}_BadgeRing", (0.1, 0.1, 0.12, 1.0), 0.2, 0.8)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(x, 0.02, 0.61))
        led = bpy.context.active_object
        led.scale = (w * 0.9, 0.02, 0.02)
        add_material(led, f"Mat_{name}_LEDGlow", color, 0.1, 0.0, color, 3.0)

    export_model("MOD_Victory_Podium_123")

def create_athletic_hurdle():
    reset_scene()
    for side_x in [-0.58, 0.58]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.018, depth=0.72, location=(side_x, 0.02, 0))
        runner = bpy.context.active_object
        runner.rotation_euler = (math.radians(90), 0, 0)
        add_material(runner, "Mat_HurdleBaseSilver", (0.85, 0.88, 0.9, 1.0), 0.2, 0.9)

        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(side_x, 0.035, -0.22))
        wt = bpy.context.active_object
        wt.scale = (0.065, 0.045, 0.16)
        add_material(wt, "Mat_CastIronWeight", (0.18, 0.18, 0.2, 1.0), 0.4, 0.8)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.016, depth=0.88, location=(side_x, 0.46, 0.32))
        col = bpy.context.active_object
        add_material(col, "Mat_HurdleUprightSilver", (0.88, 0.9, 0.92, 1.0), 0.15, 0.92)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.025, depth=0.06, location=(side_x, 0.52, 0.32))
        collar = bpy.context.active_object
        add_material(collar, "Mat_PinCollarGold", (0.95, 0.8, 0.15, 1.0), 0.2, 0.8)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.91, 0.32))
    board = bpy.context.active_object
    board.scale = (1.22, 0.075, 0.022)
    add_material(board, "Mat_HurdleBoardWhite", (0.95, 0.95, 0.98, 1.0), 0.3, 0.05)

    for i in [-0.42, -0.14, 0.14, 0.42]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(i, 0.91, 0.332))
        stripe = bpy.context.active_object
        stripe.scale = (0.12, 0.076, 0.005)
        add_material(stripe, "Mat_HurdleStripeBlack", (0.08, 0.08, 0.1, 1.0), 0.4, 0.0)

    export_model("MOD_Athletic_Hurdle_Pro")

def create_broadcast_camera_jib():
    reset_scene()
    for i in range(3):
        ang = i * (2 * math.pi / 3)
        dx = math.sin(ang) * 0.65
        dz = math.cos(ang) * 0.65
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(dx * 0.5, 0.06, dz * 0.5))
        d_arm = bpy.context.active_object
        d_arm.scale = (0.08, 0.05, 0.65)
        d_arm.rotation_euler = (0, -ang, 0)
        add_material(d_arm, "Mat_DollyArmSteel", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.06, depth=0.04, location=(dx, 0.06, dz))
        wheel = bpy.context.active_object
        wheel.rotation_euler = (math.radians(90), 0, ang)
        add_material(wheel, "Mat_CasterRubber", (0.08, 0.08, 0.08, 1.0), 0.8, 0.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.075, depth=1.2, location=(0, 0.65, 0))
    col = bpy.context.active_object
    add_material(col, "Mat_JibCenterColumn", (0.12, 0.13, 0.15, 1.0), 0.25, 0.8)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.04, depth=4.2, location=(0, 1.65, 1.1))
    main_tube = bpy.context.active_object
    main_tube.rotation_euler = (math.radians(18), 0, 0)
    add_material(main_tube, "Mat_JibCraneTruss", (0.18, 0.19, 0.22, 1.0), 0.25, 0.8)

    for ox in [-0.08, 0.08]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.005, depth=3.8, location=(ox, 1.85, 1.1))
        cable = bpy.context.active_object
        cable.rotation_euler = (math.radians(18), 0, 0)
        add_material(cable, "Mat_TensionWire", (0.8, 0.8, 0.85, 1.0), 0.1, 0.95)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.15, -1.35))
    cage = bpy.context.active_object
    cage.scale = (0.35, 0.35, 0.45)
    add_material(cage, "Mat_CounterweightCage", (0.1, 0.1, 0.12, 1.0), 0.3, 0.7)

    for i in range(6):
        bpy.ops.mesh.primitive_cylinder_add(radius=0.18, depth=0.035, location=(0, 1.15, -1.2 - i * 0.05))
        disc = bpy.context.active_object
        disc.rotation_euler = (math.radians(90), 0, 0)
        add_material(disc, "Mat_OlympicPlateBlack", (0.15, 0.15, 0.18, 1.0), 0.4, 0.5)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 2.25, 2.85))
    head = bpy.context.active_object
    head.scale = (0.22, 0.24, 0.22)
    add_material(head, "Mat_PanTiltHeadGimbal", (0.1, 0.12, 0.15, 1.0), 0.2, 0.85)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 2.38, 2.85))
    cam = bpy.context.active_object
    cam.scale = (0.18, 0.22, 0.42)
    add_material(cam, "Mat_BroadcastCamBody", (0.15, 0.16, 0.18, 1.0), 0.3, 0.6)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.08, depth=0.45, location=(0, 2.38, 3.25))
    lens = bpy.context.active_object
    lens.rotation_euler = (math.radians(90), 0, 0)
    add_material(lens, "Mat_TelephotoLensWhite", (0.9, 0.9, 0.92, 1.0), 0.2, 0.2)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 2.38, 3.48))
    shade = bpy.context.active_object
    shade.scale = (0.22, 0.22, 0.08)
    add_material(shade, "Mat_MatteBoxCarbon", (0.08, 0.08, 0.09, 1.0), 0.3, 0.4)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.025, depth=0.02, location=(0, 2.52, 2.9))
    tally = bpy.context.active_object
    add_material(tally, "Mat_TallyRedGlow", (1.0, 0.05, 0.05, 1.0), 0.1, 0.0, (1.0, 0.05, 0.05, 1.0), 5.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.22, 2.38, 2.75))
    mon = bpy.context.active_object
    mon.scale = (0.02, 0.16, 0.24)
    mon.rotation_euler = (0, math.radians(-30), 0)
    add_material(mon, "Mat_DirectorMonitor", (0.1, 0.6, 0.95, 1.0), 0.1, 0.0, (0.1, 0.6, 0.95, 1.0), 2.5)

    export_model("MOD_Broadcast_Camera_Jib")

def create_floodlight_tower():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.2, 0))
    pad = bpy.context.active_object
    pad.scale = (2.2, 0.4, 2.2)
    add_material(pad, "Mat_ConcreteBase", (0.75, 0.77, 0.8, 1.0), 0.8, 0.0)

    height = 14.0
    for sx, sz in [(-0.8, -0.8), (0.8, -0.8), (-0.8, 0.8), (0.8, 0.8)]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.065, depth=height, location=(sx * 0.65, height * 0.5, sz * 0.65))
        leg = bpy.context.active_object
        add_material(leg, "Mat_GalvanizedTrussSteel", (0.78, 0.8, 0.84, 1.0), 0.25, 0.9)

    for lvl in range(8):
        y_pos = 1.5 + lvl * 1.6
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, y_pos, 0))
        brace = bpy.context.active_object
        w = 1.6 - lvl * 0.1
        brace.scale = (w, 0.06, w)
        add_material(brace, "Mat_GalvanizedTrussSteel", (0.78, 0.8, 0.84, 1.0), 0.25, 0.9)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 12.0, 0))
    plat = bpy.context.active_object
    plat.scale = (2.4, 0.12, 1.8)
    add_material(plat, "Mat_SteelGratingPlatform", (0.3, 0.32, 0.35, 1.0), 0.4, 0.8)

    for row in range(4):
        for col in range(4):
            fx = -1.35 + col * 0.9
            fy = 12.8 + row * 0.85
            fz = 0.65

            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fx, fy, fz))
            lum = bpy.context.active_object
            lum.scale = (0.75, 0.65, 0.35)
            lum.rotation_euler = (math.radians(-24), 0, 0)
            add_material(lum, "Mat_LuminaireCasing", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(fx, fy - 0.08, fz + 0.18))
            lens = bpy.context.active_object
            lens.scale = (0.65, 0.55, 0.02)
            lens.rotation_euler = (math.radians(-24), 0, 0)
            add_material(lens, "Mat_StadiumLEDEmissive", (0.95, 0.98, 1.0, 1.0), 0.05, 0.0, (0.95, 0.98, 1.0, 1.0), 8.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.2, 0.85))
    panel = bpy.context.active_object
    panel.scale = (0.65, 0.85, 0.35)
    add_material(panel, "Mat_ElectricalTransformer", (0.65, 0.68, 0.7, 1.0), 0.35, 0.6)

    export_model("MOD_Stadium_Floodlight_Tower")

def create_trackside_led_ribbon():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.52, 0))
    frame = bpy.context.active_object
    frame.scale = (2.5, 0.95, 0.22)
    add_material(frame, "Mat_LEDChassisAnthracite", (0.12, 0.13, 0.15, 1.0), 0.3, 0.7)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.52, 0.112))
    screen = bpy.context.active_object
    screen.scale = (2.44, 0.82, 0.02)
    add_material(screen, "Mat_TracksidePixelScreen", (0.0, 0.8, 1.0, 1.0), 0.1, 0.0, (0.0, 0.8, 1.0, 1.0), 4.5)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.02, 0))
    cap = bpy.context.active_object
    cap.scale = (2.52, 0.08, 0.26)
    add_material(cap, "Mat_SafetyFoamCapYellow", (0.95, 0.82, 0.1, 1.0), 0.5, 0.0)

    for kx in [-0.95, 0.95]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.025, depth=1.1, location=(kx, 0.45, -0.45))
        leg = bpy.context.active_object
        leg.rotation_euler = (math.radians(-35), 0, 0)
        add_material(leg, "Mat_SupportKickstand", (0.2, 0.22, 0.25, 1.0), 0.3, 0.8)

    export_model("MOD_Trackside_LED_Ribbon")

def create_cryo_chamber():
    reset_scene()
    bpy.ops.mesh.primitive_cylinder_add(radius=0.78, depth=2.35, location=(0, 1.18, 0))
    body = bpy.context.active_object
    add_material(body, "Mat_TitaniumCapsuleOuter", (0.85, 0.88, 0.92, 1.0), 0.18, 0.85)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.18, 0.72))
    door = bpy.context.active_object
    door.scale = (0.75, 1.95, 0.15)
    add_material(door, "Mat_CryoDoorFrameDark", (0.1, 0.12, 0.15, 1.0), 0.25, 0.7)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.45, 0.78))
    glass = bpy.context.active_object
    glass.scale = (0.45, 0.85, 0.04)
    add_material(glass, "Mat_CryoWindowFrost", (0.2, 0.8, 0.95, 0.6), 0.05, 0.1, (0.2, 0.8, 0.95, 1.0), 2.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.78, 1.35, 0.45))
    tablet = bpy.context.active_object
    tablet.scale = (0.04, 0.28, 0.38)
    tablet.rotation_euler = (0, math.radians(-35), 0)
    add_material(tablet, "Mat_CryoTabletScreen", (0.0, 0.9, 0.85, 1.0), 0.1, 0.0, (0.0, 0.9, 0.85, 1.0), 3.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.028, depth=0.03, location=(0.78, 1.05, 0.45))
    estop = bpy.context.active_object
    estop.rotation_euler = (0, 0, math.radians(90))
    add_material(estop, "Mat_EstopMushroomRed", (0.95, 0.05, 0.05, 1.0), 0.2, 0.1)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.68, depth=0.12, location=(0, 2.38, 0))
    manifold = bpy.context.active_object
    add_material(manifold, "Mat_ExhaustManifoldLED", (0.1, 0.5, 1.0, 1.0), 0.1, 0.0, (0.1, 0.5, 1.0, 1.0), 5.0)

    export_model("MOD_Cryo_Chamber_Capsule")

def create_treadmill():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.28, 0))
    chassis = bpy.context.active_object
    chassis.scale = (0.92, 0.38, 1.95)
    add_material(chassis, "Mat_TreadmillChassisBlack", (0.1, 0.11, 0.13, 1.0), 0.35, 0.7)

    for side_x in [-0.48, 0.48]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(side_x, 0.42, 0))
        rail = bpy.context.active_object
        rail.scale = (0.14, 0.06, 1.85)
        add_material(rail, "Mat_GripTapeRailRed", (0.8, 0.15, 0.15, 1.0), 0.7, 0.1)

    for i in range(24):
        z_s = -0.85 + i * 0.074
        curve_y = 0.38 + (z_s * z_s) * 0.12
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, curve_y, z_s))
        slat = bpy.context.active_object
        slat.scale = (0.58, 0.022, 0.058)
        add_material(slat, "Mat_VulcanizedRubberSlat", (0.14, 0.14, 0.16, 1.0), 0.85, 0.0)

    for side_x in [-0.44, 0.44]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.026, depth=1.1, location=(side_x, 0.92, 0.35))
        post = bpy.context.active_object
        post.rotation_euler = (math.radians(-15), 0, 0)
        add_material(post, "Mat_HandrailSteel", (0.2, 0.22, 0.25, 1.0), 0.25, 0.85)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.024, depth=0.85, location=(side_x, 1.32, -0.05))
        bar = bpy.context.active_object
        bar.rotation_euler = (math.radians(90), 0, 0)
        add_material(bar, "Mat_SoftTouchGrip", (0.08, 0.08, 0.08, 1.0), 0.5, 0.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 1.42, 0.48))
    console = bpy.context.active_object
    console.scale = (0.35, 0.22, 0.08)
    console.rotation_euler = (math.radians(-28), 0, 0)
    add_material(console, "Mat_ConsoleLCDScreen", (0.05, 0.95, 0.8, 1.0), 0.1, 0.0, (0.05, 0.95, 0.8, 1.0), 3.5)

    export_model("MOD_Treadmill_Woodway_Curved")

def create_squat_rack():
    reset_scene()
    for ox, oz in [(-0.65, -0.65), (0.65, -0.65), (-0.65, 0.65), (0.65, 0.65)]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(ox, 1.25, oz))
        col = bpy.context.active_object
        col.scale = (0.075, 2.5, 0.075)
        add_material(col, "Mat_PowerRackSteelMatte", (0.12, 0.13, 0.15, 1.0), 0.35, 0.7)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.022, depth=1.35, location=(0, 2.45, 0.65))
    bar = bpy.context.active_object
    bar.rotation_euler = (0, 0, math.radians(90))
    add_material(bar, "Mat_PullupKnurledSteel", (0.85, 0.87, 0.9, 1.0), 0.2, 0.9)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.015, depth=2.2, location=(0, 1.38, 0.65))
    bb = bpy.context.active_object
    bb.rotation_euler = (0, 0, math.radians(90))
    add_material(bb, "Mat_OlympicBarbellChrome", (0.92, 0.94, 0.96, 1.0), 0.1, 0.95)

    plates_config = [
        ("Red_25kg", 0.22, 0.048, (0.9, 0.1, 0.1, 1.0)),
        ("Blue_20kg", 0.22, 0.042, (0.1, 0.35, 0.85, 1.0)),
        ("Yellow_15kg", 0.20, 0.036, (0.95, 0.8, 0.1, 1.0)),
        ("Green_10kg", 0.18, 0.032, (0.15, 0.75, 0.2, 1.0)),
    ]

    for side in [-1, 1]:
        for name, rad, thick, col in plates_config:
            px = side * (0.82 + (0.22 - rad) * 0.1 + (thick * 0.5))
            bpy.ops.mesh.primitive_cylinder_add(radius=rad, depth=thick, location=(px, 1.38, 0.65))
            plate = bpy.context.active_object
            plate.rotation_euler = (0, 0, math.radians(90))
            add_material(plate, f"Mat_Bumper_{name}", col, 0.3, 0.1)

        bpy.ops.mesh.primitive_cylinder_add(radius=0.04, depth=0.04, location=(side * 1.02, 1.38, 0.65))
        collar = bpy.context.active_object
        collar.rotation_euler = (0, 0, math.radians(90))
        add_material(collar, "Mat_CollarClampChrome", (0.95, 0.95, 0.98, 1.0), 0.1, 0.95)

    export_model("MOD_Squat_Rack_Olympic")

def create_modern_bench():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.22, 0))
    concrete = bpy.context.active_object
    concrete.scale = (2.2, 0.38, 0.72)
    add_material(concrete, "Mat_CastConcreteWhite", (0.9, 0.91, 0.93, 1.0), 0.6, 0.05)

    for i in range(4):
        z_s = -0.22 + i * 0.145
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.44, z_s))
        slat = bpy.context.active_object
        slat.scale = (2.12, 0.045, 0.11)
        add_material(slat, "Mat_TeakHardwood", (0.58, 0.36, 0.18, 1.0), 0.4, 0.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.04, 0.32))
    led = bpy.context.active_object
    led.scale = (2.05, 0.02, 0.02)
    add_material(led, "Mat_BenchLEDWashWarm", (1.0, 0.85, 0.6, 1.0), 0.1, 0.0, (1.0, 0.85, 0.6, 1.0), 3.5)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.55, 0))
    arm = bpy.context.active_object
    arm.scale = (0.05, 0.18, 0.62)
    add_material(arm, "Mat_StainlessArmrest", (0.85, 0.87, 0.9, 1.0), 0.2, 0.9)

    export_model("MOD_Bench_Modern_Park")

def create_bollard_light():
    reset_scene()
    bpy.ops.mesh.primitive_cylinder_add(radius=0.14, depth=0.06, location=(0, 0.03, 0))
    base = bpy.context.active_object
    add_material(base, "Mat_BollardChassisDark", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.095, depth=0.88, location=(0, 0.48, 0))
    body = bpy.context.active_object
    add_material(body, "Mat_BollardChassisDark", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

    for i in range(4):
        y_r = 0.82 + i * 0.055
        bpy.ops.mesh.primitive_cylinder_add(radius=0.11, depth=0.018, location=(0, y_r, 0))
        ring = bpy.context.active_object
        add_material(ring, "Mat_BollardChassisDark", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.08, depth=0.22, location=(0, 0.90, 0))
    light = bpy.context.active_object
    add_material(light, "Mat_BollardLEDEmissive", (0.4, 0.85, 1.0, 1.0), 0.05, 0.0, (0.4, 0.85, 1.0, 1.0), 4.5)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.115, depth=0.035, location=(0, 1.04, 0))
    cap = bpy.context.active_object
    add_material(cap, "Mat_BollardChassisDark", (0.15, 0.16, 0.18, 1.0), 0.3, 0.7)

    export_model("MOD_Bollard_Light_LED")

def create_manicured_hedge():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.04, 0))
    curb = bpy.context.active_object
    curb.scale = (2.48, 0.08, 0.82)
    add_material(curb, "Mat_GraniteCurbStone", (0.5, 0.52, 0.55, 1.0), 0.65, 0.1)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.65, 0))
    hedge = bpy.context.active_object
    hedge.scale = (2.4, 1.15, 0.74)
    add_material(hedge, "Mat_BoxwoodLeavesDense", (0.12, 0.42, 0.1, 1.0), 0.65, 0.0)

    export_model("MOD_Hedge_Manicured_Boxwood")

def create_physio_massage_table():
    reset_scene()
    for x in [-0.88, 0.88]:
        for z in [-0.28, 0.28]:
            bpy.ops.mesh.primitive_cylinder_add(radius=0.024, depth=0.68, location=(x, 0.34, z))
            leg = bpy.context.active_object
            add_material(leg, "Mat_PhysioAluminumLegs", (0.82, 0.84, 0.88, 1.0), 0.18, 0.92)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.004, depth=1.75, location=(0, 0.28, 0))
    cable = bpy.context.active_object
    cable.rotation_euler = (0, 0, math.radians(90))
    add_material(cable, "Mat_TensionCableSteel", (0.9, 0.9, 0.95, 1.0), 0.1, 0.95)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.72, 0))
    top = bpy.context.active_object
    top.scale = (2.12, 0.12, 0.82)
    add_material(top, "Mat_MedicalVinylNavy", (0.08, 0.15, 0.28, 1.0), 0.35, 0.05)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.14, depth=0.08, location=(1.18, 0.74, 0))
    cradle = bpy.context.active_object
    add_material(cradle, "Mat_MedicalVinylNavy", (0.08, 0.15, 0.28, 1.0), 0.35, 0.05)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(1.18, 0.52, 0))
    arm_shelf = bpy.context.active_object
    arm_shelf.scale = (0.22, 0.04, 0.42)
    add_material(arm_shelf, "Mat_MedicalVinylNavy", (0.08, 0.15, 0.28, 1.0), 0.35, 0.05)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.065, depth=0.48, location=(-0.68, 0.83, 0))
    towel = bpy.context.active_object
    towel.rotation_euler = (math.radians(90), 0, 0)
    add_material(towel, "Mat_TerryclothTowelWhite", (0.95, 0.95, 0.98, 1.0), 0.85, 0.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.035, depth=0.16, location=(-0.82, 0.83, 0.3))
    bottle = bpy.context.active_object
    add_material(bottle, "Mat_LotionBottleCyan", (0.1, 0.75, 0.9, 1.0), 0.2, 0.1)

    export_model("MOD_Physio_Massage_Table")

def create_ice_bath():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.46, 0))
    chassis = bpy.context.active_object
    chassis.scale = (1.82, 0.88, 0.98)
    add_material(chassis, "Mat_ThermoWoodCedar", (0.55, 0.35, 0.18, 1.0), 0.45, 0.0)

    for cx, cz in [(-0.91, -0.49), (0.91, -0.49), (-0.91, 0.49), (0.91, 0.49)]:
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, 0.46, cz))
        bracket = bpy.context.active_object
        bracket.scale = (0.05, 0.89, 0.05)
        add_material(bracket, "Mat_SteelCornerBracket", (0.12, 0.12, 0.14, 1.0), 0.3, 0.75)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.91, 0))
    rim = bpy.context.active_object
    rim.scale = (1.92, 0.06, 1.06)
    add_material(rim, "Mat_ThermoWoodCedar", (0.55, 0.35, 0.18, 1.0), 0.45, 0.0)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.78, 0))
    water = bpy.context.active_object
    water.scale = (1.58, 0.02, 0.78)
    add_material(water, "Mat_IceWaterGlow", (0.1, 0.85, 0.95, 0.75), 0.05, 0.1, (0.1, 0.85, 0.95, 1.0), 2.5)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(1.25, 0.38, 0))
    chiller = bpy.context.active_object
    chiller.scale = (0.52, 0.72, 0.58)
    add_material(chiller, "Mat_ChillerSteelUnit", (0.25, 0.26, 0.28, 1.0), 0.25, 0.85)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(1.25, 0.62, 0.30))
    temp_led = bpy.context.active_object
    temp_led.scale = (0.24, 0.08, 0.02)
    add_material(temp_led, "Mat_TempDisplayCyan", (0.05, 0.95, 0.9, 1.0), 0.1, 0.0, (0.05, 0.95, 0.9, 1.0), 4.0)

    export_model("MOD_Ice_Bath_Cold_Plunge")

def create_water_bottle_station():
    reset_scene()
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.45, 0))
    table = bpy.context.active_object
    table.scale = (1.45, 0.88, 0.75)
    add_material(table, "Mat_TableClothNavy", (0.08, 0.15, 0.28, 1.0), 0.7, 0.0)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.22, depth=0.55, location=(-0.42, 1.18, 0))
    cooler = bpy.context.active_object
    add_material(cooler, "Mat_GatoradeCoolerOrange", (0.95, 0.45, 0.05, 1.0), 0.3, 0.1)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.23, depth=0.08, location=(-0.42, 1.48, 0))
    lid = bpy.context.active_object
    add_material(lid, "Mat_CoolerLidWhite", (0.95, 0.95, 0.95, 1.0), 0.3, 0.1)

    for c_idx, cx in enumerate([0.15, 0.52]):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(cx, 0.95, 0))
        caddy = bpy.context.active_object
        caddy.scale = (0.28, 0.12, 0.38)
        add_material(caddy, "Mat_BottleCaddyBlack", (0.12, 0.12, 0.14, 1.0), 0.4, 0.3)

        for bx in [-0.08, 0.08]:
            for bz in [-0.12, 0.0, 0.12]:
                bpy.ops.mesh.primitive_cylinder_add(radius=0.034, depth=0.22, location=(cx + bx, 1.02, bz))
                bot = bpy.context.active_object
                b_col = (0.95, 0.78, 0.15, 1.0) if (c_idx) % 2 == 0 else (0.0, 0.75, 0.95, 1.0)
                add_material(bot, f"Mat_SportBottle_{c_idx}_{bx}_{bz}", b_col, 0.3, 0.1)

    export_model("MOD_Water_Bottle_Station")

def create_camera_dolly_track():
    reset_scene()
    for side in [-1, 1]:
        z_pos = side * 0.28
        bpy.ops.mesh.primitive_cylinder_add(radius=0.026, depth=4.2, location=(0, 0.045, z_pos))
        rail = bpy.context.active_object
        rail.rotation_euler = (0, math.radians(90), 0)
        add_material(rail, "Mat_DollyRailPrecisionSilver", (0.88, 0.9, 0.94, 1.0), 0.15, 0.95)

    for i in range(7):
        rx = -1.8 + i * 0.6
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(rx, 0.02, 0))
        sleeper = bpy.context.active_object
        sleeper.scale = (0.06, 0.035, 0.72)
        add_material(sleeper, "Mat_TrackSleeperTieDark", (0.2, 0.22, 0.25, 1.0), 0.3, 0.8)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.12, 0))
    sled = bpy.context.active_object
    sled.scale = (0.78, 0.075, 0.68)
    add_material(sled, "Mat_CarbonFiberSled", (0.1, 0.11, 0.13, 1.0), 0.3, 0.6)

    for wx, wz in [(-0.32, -0.28), (0.32, -0.28), (-0.32, 0.28), (0.32, 0.28)]:
        bpy.ops.mesh.primitive_cylinder_add(radius=0.045, depth=0.04, location=(wx, 0.06, wz))
        wh = bpy.context.active_object
        wh.rotation_euler = (math.radians(90), 0, 0)
        add_material(wh, "Mat_PolyurethaneWheelRed", (0.85, 0.15, 0.15, 1.0), 0.4, 0.1)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0.28, 0))
    cam = bpy.context.active_object
    cam.scale = (0.26, 0.18, 0.32)
    add_material(cam, "Mat_TrackingCamBody", (0.14, 0.15, 0.18, 1.0), 0.25, 0.7)

    bpy.ops.mesh.primitive_cylinder_add(radius=0.075, depth=0.25, location=(0, 0.28, -0.22))
    lens = bpy.context.active_object
    lens.rotation_euler = (math.radians(90), 0, 0)
    add_material(lens, "Mat_TrackingLensGlass", (0.9, 0.9, 0.95, 1.0), 0.1, 0.9)

    export_model("MOD_Camera_Dolly_Track")

if __name__ == "__main__":
    print("=== STARTING ULTRA HIGH-DETAIL 3D MODEL GENERATION IN BLENDER ===")
    create_starting_blocks()
    create_timing_laser_anemometer()
    create_high_jump_mat()
    create_victory_podium()
    create_athletic_hurdle()
    create_broadcast_camera_jib()
    create_floodlight_tower()
    create_trackside_led_ribbon()
    create_cryo_chamber()
    create_treadmill()
    create_squat_rack()
    create_modern_bench()
    create_bollard_light()
    create_manicured_hedge()
    create_physio_massage_table()
    create_ice_bath()
    create_water_bottle_station()
    create_camera_dolly_track()
    print("=== ALL 18 ULTRA HIGH-DETAIL 3D FBX MODELS GENERATED AND EXPORTED SUCCESSFULLY ===")
