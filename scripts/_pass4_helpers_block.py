# ==============================================================================
# Pass 4 photorealism helpers (shade smooth, subdiv, bevel, trees, people)
# ==============================================================================
def shade_smooth(obj):
    """Shade-smooth every mesh so curved surfaces stop looking faceted."""
    if obj is None or getattr(obj, "type", "") != "MESH" or getattr(obj, "data", None) is None:
        return obj
    me = obj.data
    try:
        me.shade_smooth()
        return obj
    except Exception:
        pass
    try:
        n = len(me.polygons)
        if n:
            me.polygons.foreach_set("use_smooth", [True] * n)
            me.update()
    except Exception:
        pass
    try:
        for o in bpy.context.view_layer.objects:
            o.select_set(False)
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.shade_smooth()
    except Exception:
        pass
    return obj


def add_subdiv(obj, levels=2):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        if any(getattr(m, "type", "") == "SUBSURF" for m in obj.modifiers):
            for m in obj.modifiers:
                if getattr(m, "type", "") == "SUBSURF":
                    m.levels = max(getattr(m, "levels", 1), levels)
                    m.render_levels = max(getattr(m, "render_levels", 1), levels)
            return obj
        mod = obj.modifiers.new("Pass4_SubD", "SUBSURF")
        mod.levels = int(levels)
        mod.render_levels = int(levels)
        try:
            mod.subdivision_type = "CATMULL_CLARK"
        except Exception:
            pass
    except Exception as e:
        print(f"  [Notice] add_subdiv {getattr(obj,'name','?')}: {e}")
    return obj


def add_bevel(obj, width=0.12, segments=3):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        if any(getattr(m, "type", "") == "BEVEL" for m in obj.modifiers):
            return obj
        mod = obj.modifiers.new("Pass4_Bevel", "BEVEL")
        mod.width = float(width)
        mod.segments = int(segments)
        try:
            mod.limit_method = "ANGLE"
            mod.angle_limit = math.radians(28.0)
        except Exception:
            pass
        try:
            mod.miter_outer = "MITER_ARC"
        except Exception:
            pass
        try:
            mod.affect = "EDGES"
        except Exception:
            pass
    except Exception as e:
        print(f"  [Notice] add_bevel {getattr(obj,'name','?')}: {e}")
    return obj


def add_solidify(obj, thickness=0.22):
    if obj is None or getattr(obj, "type", "") != "MESH":
        return obj
    try:
        if any(getattr(m, "type", "") == "SOLIDIFY" for m in obj.modifiers):
            return obj
        mod = obj.modifiers.new("Pass4_Solid", "SOLIDIFY")
        mod.thickness = float(thickness)
        try:
            mod.offset = 0.0
        except Exception:
            pass
    except Exception:
        pass
    return obj


def load_image_tex(mat, path, scale=0.12, sat=1.0, val=1.0, rough_path=None, projection="BOX"):
    if mat is None or not getattr(mat, "use_nodes", False):
        return mat
    bsdf = None
    for n in mat.node_tree.nodes:
        if n.type == "BSDF_PRINCIPLED":
            bsdf = n
            break
    if bsdf is None:
        return mat
    _plug_albedo_image(mat, bsdf, path, scale=scale, sat=sat, val=val,
                       rough_path=rough_path, projection=projection)
    return mat


def polish_building(objs, subdiv=None, bevel=None, solidify=None, bevel_width=0.14):
    """Apply shade-smooth to EVERY mesh; subdiv/bevel only on named hero pieces."""
    subdiv = list(subdiv or [])
    bevel = list(bevel or [])
    solidify = list(solidify or [])
    for obj in objs:
        if obj is None:
            continue
        shade_smooth(obj)
        name = getattr(obj, "name", "")
        if any(k in name for k in subdiv):
            add_subdiv(obj, 2)
        if any(k in name for k in bevel):
            w = bevel_width
            if "Mall" in name or "Cantilever" in name:
                w = 0.22
            elif "Museum" in name or "Colonnade" in name or "Arch" in name:
                w = 0.18
            add_bevel(obj, width=w, segments=4)
        if any(k in name for k in solidify):
            add_solidify(obj, 0.20)
    return objs


def finish_building(objs, center_loc, subdiv=None, bevel=None, solidify=None, bevel_width=0.14):
    cleaned = _place_and_ground(objs, center_loc)
    polish_building(cleaned, subdiv=subdiv, bevel=bevel, solidify=solidify, bevel_width=bevel_width)
    return cleaned


def make_tree(bm, x, y, z, height=7.0, trunk_idx=0, leaf_idx=1, n_foliage=None):
    """Trunk cylinder + 8-20 foliage icospheres of varying scale. Shade-smooth later."""
    h = max(2.8, float(height))
    seed = int(abs(x * 17.31 + y * 9.17 + h * 3.1))
    n = n_foliage if n_foliage is not None else 10 + (seed % 9)  # 10-18
    n = max(8, min(20, int(n)))
    trunk_r = max(0.13, h * 0.038)
    trunk_h = h * 0.42
    add_bmesh_cylinder(
        bm, trunk_r, trunk_h, 12, True,
        mathutils.Matrix.Translation((x, y, z + trunk_h * 0.50)),
        mat_idx=trunk_idx,
    )
    # slightly tapered upper trunk
    add_bmesh_cylinder(
        bm, trunk_r * 0.62, trunk_h * 0.38, 10, True,
        mathutils.Matrix.Translation((x, y, z + trunk_h * 0.88)),
        mat_idx=trunk_idx,
    )
    crown_z = z + h * 0.58
    golden = 2.399963229728653
    for i in range(n):
        a = i * golden + (seed % 7) * 0.17
        elev = (i / max(1, n - 1))
        rad = h * (0.16 + 0.10 * (0.5 + 0.5 * math.sin(i * 1.73 + seed)))
        off_r = h * (0.08 + 0.16 * (0.35 + 0.65 * math.sin(i * 2.11)))
        tz = crown_z + (elev - 0.45) * h * 0.38
        tx = x + math.cos(a) * off_r
        ty = y + math.sin(a) * off_r
        squash = 0.78 + 0.18 * math.sin(i * 0.9)
        add_bmesh_icosphere(
            bm, 2, rad,
            mathutils.Matrix.Translation((tx, ty, tz))
            @ mathutils.Matrix.Diagonal((1.05, 1.02, squash, 1.0)),
            mat_idx=leaf_idx,
        )
    return n


def make_cypress(bm, x, y, z, height=8.5, trunk_idx=0, leaf_idx=1):
    """Elongated foliage clusters stacked along a trunk — not a perfect cone."""
    h = max(4.0, float(height))
    add_bmesh_cylinder(
        bm, max(0.08, h * 0.018), h * 0.28, 10, True,
        mathutils.Matrix.Translation((x, y, z + h * 0.14)),
        mat_idx=trunk_idx,
    )
    n = 9
    for i in range(n):
        t = i / (n - 1)
        zz = z + h * (0.16 + 0.80 * t)
        rad = h * (0.11 * (1.0 - 0.78 * t) + 0.025)
        jx = 0.07 * math.sin(i * 1.9 + x)
        jy = 0.07 * math.cos(i * 1.6 + y)
        add_bmesh_icosphere(
            bm, 2, rad,
            mathutils.Matrix.Translation((x + jx, y + jy, zz))
            @ mathutils.Matrix.Diagonal((0.78, 0.78, 1.55, 1.0)),
            mat_idx=leaf_idx,
        )
        if i % 2 == 0 and i < n - 1:
            add_bmesh_icosphere(
                bm, 1, rad * 0.62,
                mathutils.Matrix.Translation((x - jx * 1.4, y + jy * 1.2, zz + 0.18 * h / n))
                @ mathutils.Matrix.Diagonal((0.70, 0.70, 1.35, 1.0)),
                mat_idx=leaf_idx,
            )


def make_person(bm, x, y, z, mat_idx=0, yaw=0.0, seed=0):
    """1.7 m capsule person (body + head) for scale."""
    rot = mathutils.Matrix.Rotation(float(yaw), 4, "Z")
    origin = mathutils.Vector((x, y, z))
    # legs
    add_bmesh_cylinder(
        bm, 0.09, 0.78, 8, True,
        mathutils.Matrix.Translation(origin + mathutils.Vector((0.06, 0.0, 0.39))) @ rot,
        mat_idx=mat_idx,
    )
    add_bmesh_cylinder(
        bm, 0.09, 0.78, 8, True,
        mathutils.Matrix.Translation(origin + mathutils.Vector((-0.06, 0.0, 0.39))) @ rot,
        mat_idx=mat_idx,
    )
    # torso
    add_bmesh_cylinder(
        bm, 0.17, 0.62, 10, True,
        mathutils.Matrix.Translation(origin + mathutils.Vector((0.0, 0.0, 1.05))) @ rot,
        mat_idx=mat_idx,
    )
    # head
    add_bmesh_icosphere(
        bm, 1, 0.125,
        mathutils.Matrix.Translation(origin + mathutils.Vector((0.0, 0.0, 1.52))),
        mat_idx=mat_idx,
    )
    # arms
    add_bmesh_cylinder(
        bm, 0.055, 0.55, 6, True,
        mathutils.Matrix.Translation(origin + mathutils.Vector((0.22, 0.0, 1.08)))
        @ rot @ mathutils.Matrix.Rotation(math.radians(12.0), 4, "Y"),
        mat_idx=mat_idx,
    )
    add_bmesh_cylinder(
        bm, 0.055, 0.55, 6, True,
        mathutils.Matrix.Translation(origin + mathutils.Vector((-0.22, 0.0, 1.08)))
        @ rot @ mathutils.Matrix.Rotation(math.radians(-12.0), 4, "Y"),
        mat_idx=mat_idx,
    )


def scatter_people(collection, mats, points, name="Hero_People"):
    """Build 20-40 capsule people as one mesh."""
    if not points:
        return None
    obj, mesh = _new_obj(name, collection)
    bm = bmesh.new()
    crowd = _M(mats, "MAT_Crowd", "MAT_Titanium_Dark")
    white = _M(mats, "MAT_White_Smooth", "MAT_Concrete_White")
    wood = _M(mats, "MAT_Wood_Rib", "MAT_Wood_Bench")
    cyan = _M(mats, "MAT_Neon_Cyan")
    for i, pt in enumerate(points):
        x, y = pt[0], pt[1]
        z = pt[2] if len(pt) > 2 else 0.02
        yaw = (i * 0.73) % (2.0 * math.pi)
        make_person(bm, x, y, z, mat_idx=i % 3, yaw=yaw, seed=i)
    _commit(bm, mesh, obj, [crowd, white, wood, cyan])
    shade_smooth(obj)
    return obj


def grass_shader_nodes(nodes, links, bsdf):
    """Large-park grass: noise color variation, not a flat disk."""
    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-700, 0)
    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-480, 40)
    noise.inputs["Scale"].default_value = 7.5
    noise.inputs["Detail"].default_value = 8.0
    try:
        noise.inputs["Roughness"].default_value = 0.62
    except Exception:
        pass
    noise2 = nodes.new("ShaderNodeTexNoise")
    noise2.location = (-480, -180)
    noise2.inputs["Scale"].default_value = 28.0
    noise2.inputs["Detail"].default_value = 4.0
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.location = (-240, 80)
    ramp.color_ramp.elements[0].position = 0.18
    ramp.color_ramp.elements[0].color = (0.05, 0.16, 0.04, 1.0)
    ramp.color_ramp.elements[1].position = 0.82
    ramp.color_ramp.elements[1].color = (0.18, 0.42, 0.09, 1.0)
    mid = ramp.color_ramp.elements.new(0.48)
    mid.color = (0.10, 0.30, 0.07, 1.0)
    bump = nodes.new("ShaderNodeBump")
    bump.location = (-80, -160)
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.04
    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    links.new(tex_coord.outputs["Object"], noise2.inputs["Vector"])
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(noise2.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
