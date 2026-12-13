from __future__ import annotations

import math
from pathlib import Path

import numpy as np
import trimesh
from trimesh.transformations import rotation_matrix


OUT_PATH = Path("assets/models/beijing_national_stadium.glb")

TRACK_COLOR = np.array([176, 58, 38, 255], dtype=np.uint8)
FIELD_COLOR = np.array([42, 113, 65, 255], dtype=np.uint8)
SEAT_RED = np.array([136, 43, 54, 255], dtype=np.uint8)
SEAT_DARK = np.array([45, 51, 64, 255], dtype=np.uint8)
STEEL = np.array([166, 176, 186, 255], dtype=np.uint8)
STEEL_DARK = np.array([95, 104, 117, 255], dtype=np.uint8)
CONCRETE = np.array([112, 117, 124, 255], dtype=np.uint8)
LIGHTS = np.array([244, 243, 232, 255], dtype=np.uint8)


def oval_points(rx: float, ry: float, segments: int, z: float) -> np.ndarray:
    angles = np.linspace(0.0, 2.0 * math.pi, segments, endpoint=False)
    pts = np.stack(
        [rx * np.cos(angles), ry * np.sin(angles), np.full(segments, z)],
        axis=1,
    )
    return pts


def colorize(mesh: trimesh.Trimesh, color: np.ndarray) -> trimesh.Trimesh:
    mesh.visual.vertex_colors = np.tile(color, (len(mesh.vertices), 1))
    return mesh


def ring_mesh(
    outer_rx: float,
    outer_ry: float,
    inner_rx: float,
    inner_ry: float,
    z_outer_top: float,
    z_inner_top: float,
    z_outer_bottom: float,
    z_inner_bottom: float,
    color: np.ndarray,
    segments: int = 192,
) -> trimesh.Trimesh:
    outer_top = oval_points(outer_rx, outer_ry, segments, z_outer_top)
    inner_top = oval_points(inner_rx, inner_ry, segments, z_inner_top)
    outer_bottom = oval_points(outer_rx, outer_ry, segments, z_outer_bottom)
    inner_bottom = oval_points(inner_rx, inner_ry, segments, z_inner_bottom)
    vertices = np.vstack([outer_top, inner_top, outer_bottom, inner_bottom])
    faces: list[list[int]] = []

    def quad(a0: int, a1: int, b0: int, b1: int, inward: bool = False) -> None:
        if inward:
            faces.append([a0, b1, b0])
            faces.append([a0, a1, b1])
        else:
            faces.append([a0, b0, b1])
            faces.append([a0, b1, a1])

    for i in range(segments):
        j = (i + 1) % segments
        # Top surface.
        quad(i, j, segments + i, segments + j, inward=False)
        # Bottom surface.
        quad(2 * segments + i, 2 * segments + j, 3 * segments + i, 3 * segments + j, inward=True)
        # Outer wall.
        quad(i, j, 2 * segments + i, 2 * segments + j, inward=False)
        # Inner wall.
        quad(segments + i, segments + j, 3 * segments + i, 3 * segments + j, inward=True)

    mesh = trimesh.Trimesh(vertices=vertices, faces=np.asarray(faces), process=False)
    return colorize(mesh, color)


def oval_disc(
    rx: float,
    ry: float,
    z_top: float,
    z_bottom: float,
    color: np.ndarray,
    segments: int = 192,
) -> trimesh.Trimesh:
    top = oval_points(rx, ry, segments, z_top)
    bottom = oval_points(rx, ry, segments, z_bottom)
    vertices = np.vstack([top, bottom])
    faces: list[list[int]] = []
    for i in range(segments):
        j = (i + 1) % segments
        faces.append([i, segments + i, segments + j])
        faces.append([i, segments + j, j])
    mesh = trimesh.Trimesh(vertices=vertices, faces=np.asarray(faces), process=False)
    return colorize(mesh, color)


def beam_box(p0: np.ndarray, p1: np.ndarray, width: float, height: float, color: np.ndarray) -> trimesh.Trimesh:
    delta = p1 - p0
    length = float(np.linalg.norm(delta))
    if length < 1e-6:
        raise ValueError("Beam endpoints are too close")

    mesh = trimesh.creation.box(extents=(length, width, height))
    transform = trimesh.geometry.align_vectors([1.0, 0.0, 0.0], delta / length)
    mesh.apply_transform(transform)
    mesh.apply_translation((p0 + p1) / 2.0)
    return colorize(mesh, color)


def pole_tower(x: float, y: float, height: float, width: float, color: np.ndarray) -> trimesh.Trimesh:
    mesh = trimesh.creation.box(extents=(width, width, height))
    mesh.apply_translation([x, y, height / 2.0])
    return colorize(mesh, color)


def seat_ring(
    rx: float,
    ry: float,
    z: float,
    count: int,
    seat_width: float,
    seat_depth: float,
    seat_height: float,
    seed: int,
    colors: list[np.ndarray],
) -> trimesh.Trimesh:
    rng = np.random.default_rng(seed)
    geoms: list[trimesh.Trimesh] = []
    angles = np.linspace(0.0, 2.0 * math.pi, count, endpoint=False)
    for i, angle in enumerate(angles):
        wobble = 1.0 + rng.uniform(-0.03, 0.03)
        x = math.cos(angle) * rx * wobble
        y = math.sin(angle) * ry * wobble
        block = trimesh.creation.box(extents=(seat_width, seat_depth, seat_height))
        block.apply_transform(rotation_matrix(angle + math.pi / 2.0, [0, 0, 1]))
        block.apply_translation([x, y, z + rng.uniform(-0.04, 0.08)])
        block.visual.vertex_colors = np.tile(colors[i % len(colors)], (len(block.vertices), 1))
        geoms.append(block)
    return trimesh.util.concatenate(geoms)


def track_marking(rx: float, ry: float, z: float, width: float, color: np.ndarray, count: int = 180) -> trimesh.Trimesh:
    pts = oval_points(rx, ry, count, z)
    geoms: list[trimesh.Trimesh] = []
    for i in range(count):
        j = (i + 1) % count
        seg = beam_box(pts[i], pts[j], width, 0.03, color)
        geoms.append(seg)
    return trimesh.util.concatenate(geoms)


def arch_block(x: float, y: float, z: float, width: float, depth: float, height: float, color: np.ndarray) -> trimesh.Trimesh:
    block = trimesh.creation.box(extents=(width, depth, height))
    block.apply_translation([x, y, z + height / 2.0])
    return colorize(block, color)


def banner_strip(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    color: np.ndarray,
) -> trimesh.Trimesh:
    panel = trimesh.creation.box(extents=(width, depth, height))
    panel.apply_translation([x, y, z + height / 2.0])
    return colorize(panel, color)


def tree_cluster(x: float, y: float, trunk_h: float, crown_r: float, seed: int) -> list[trimesh.Trimesh]:
    rng = np.random.default_rng(seed)
    items: list[trimesh.Trimesh] = []
    trunk = trimesh.creation.cylinder(radius=0.28, height=trunk_h, sections=16)
    trunk.apply_translation([x, y, trunk_h / 2.0])
    trunk.visual.vertex_colors = np.tile(np.array([92, 64, 49, 255], dtype=np.uint8), (len(trunk.vertices), 1))
    items.append(trunk)
    for idx, scale in enumerate([1.0, 0.84, 0.68]):
        leaf = trimesh.creation.icosphere(subdivisions=2, radius=crown_r * scale)
        leaf.apply_translation([x + rng.uniform(-0.2, 0.2), y + rng.uniform(-0.2, 0.2), trunk_h + crown_r * 0.65 * scale])
        color = np.array([44 + idx * 6, 98 + idx * 8, 58 + idx * 4, 255], dtype=np.uint8)
        leaf.visual.vertex_colors = np.tile(color, (len(leaf.vertices), 1))
        items.append(leaf)
    return items


def ring_rail(rx: float, ry: float, z: float, count: int, color: np.ndarray) -> trimesh.Trimesh:
    pts = oval_points(rx, ry, count, z)
    geoms: list[trimesh.Trimesh] = []
    for i in range(count):
        j = (i + 1) % count
        post = pole_tower(pts[i][0], pts[i][1], 1.2, 0.14, color)
        rail = beam_box(pts[i], pts[j], 0.11, 0.11, color)
        geoms.append(post)
        geoms.append(rail)
    return trimesh.util.concatenate(geoms)


def olympic_ring_set(center_x: float, center_y: float, z: float, scale: float) -> list[trimesh.Trimesh]:
    colors = [
        np.array([0, 91, 187, 255], dtype=np.uint8),
        np.array([0, 0, 0, 255], dtype=np.uint8),
        np.array([221, 0, 0, 255], dtype=np.uint8),
        np.array([255, 177, 0, 255], dtype=np.uint8),
        np.array([0, 146, 70, 255], dtype=np.uint8),
    ]
    rings: list[trimesh.Trimesh] = []
    positions = [
        (-1.3, 0.0),
        (0.0, 0.0),
        (1.3, 0.0),
        (-0.65, -1.05),
        (0.65, -1.05),
    ]
    for idx, ((dx, dy), color) in enumerate(zip(positions, colors)):
        torus = trimesh.creation.torus(
            major_radius=1.0 * scale,
            minor_radius=0.18 * scale,
            major_sections=48,
            minor_sections=24,
        )
        torus.apply_translation([center_x + dx * scale * 1.7, center_y + dy * scale * 1.7, z + (0.1 if idx >= 3 else 0.0)])
        torus.visual.vertex_colors = np.tile(color, (len(torus.vertices), 1))
        rings.append(torus)
    return rings


def stepped_stairs(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    steps: int,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    parts: list[trimesh.Trimesh] = []
    step_h = height / steps
    step_d = depth / steps
    for i in range(steps):
        tread = trimesh.creation.box(extents=(width, step_d, step_h * 0.85))
        tread.apply_translation([x, y - depth / 2.0 + step_d * (i + 0.5), z + step_h * (i + 0.5)])
        tread.visual.vertex_colors = np.tile(color, (len(tread.vertices), 1))
        parts.append(tread)
    return parts


def turnstile_bank(
    x: float,
    y: float,
    z: float,
    count: int,
    span: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    parts: list[trimesh.Trimesh] = []
    for i, offset in enumerate(np.linspace(-(span / 2.0), span / 2.0, count)):
        core = trimesh.creation.cylinder(radius=0.14, height=1.0, sections=12)
        core.apply_translation([x + offset, y, z + 0.5])
        core.visual.vertex_colors = np.tile(color, (len(core.vertices), 1))
        parts.append(core)
        bar = trimesh.creation.box(extents=(0.9, 0.12, 0.1))
        bar.apply_translation([x + offset + 0.38, y, z + 1.05 + (i % 2) * 0.02])
        bar.apply_transform(rotation_matrix(math.pi / 6.0 * (-1 if i % 2 else 1), [0, 0, 1]))
        bar.visual.vertex_colors = np.tile(np.array([224, 226, 230, 255], dtype=np.uint8), (len(bar.vertices), 1))
        parts.append(bar)
    return parts


def entrance_portal(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    base = trimesh.creation.box(extents=(width, depth, height * 0.32))
    base.apply_translation([x, y, z + height * 0.16])
    base.visual.vertex_colors = np.tile(color, (len(base.vertices), 1))
    pieces.append(base)
    tower_l = trimesh.creation.box(extents=(width * 0.16, depth, height))
    tower_l.apply_translation([x - width * 0.42, y, z + height / 2.0])
    tower_l.visual.vertex_colors = np.tile(color, (len(tower_l.vertices), 1))
    pieces.append(tower_l)
    tower_r = trimesh.creation.box(extents=(width * 0.16, depth, height))
    tower_r.apply_translation([x + width * 0.42, y, z + height / 2.0])
    tower_r.visual.vertex_colors = np.tile(color, (len(tower_r.vertices), 1))
    pieces.append(tower_r)
    arch = trimesh.creation.cylinder(radius=width * 0.34, height=depth, sections=24)
    arch.apply_transform(rotation_matrix(math.pi / 2.0, [1, 0, 0]))
    arch.apply_translation([x, y, z + height * 0.72])
    arch.visual.vertex_colors = np.tile(np.array([234, 236, 240, 255], dtype=np.uint8), (len(arch.vertices), 1))
    pieces.append(arch)
    return pieces


def sponsor_pylon(
    x: float,
    y: float,
    z: float,
    height: float,
    width: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    parts: list[trimesh.Trimesh] = []
    body = trimesh.creation.box(extents=(width, width, height))
    body.apply_translation([x, y, z + height / 2.0])
    body.visual.vertex_colors = np.tile(color, (len(body.vertices), 1))
    parts.append(body)
    cap = trimesh.creation.icosphere(subdivisions=1, radius=width * 0.8)
    cap.apply_translation([x, y, z + height + width * 0.4])
    cap.visual.vertex_colors = np.tile(np.array([255, 224, 128, 255], dtype=np.uint8), (len(cap.vertices), 1))
    parts.append(cap)
    return parts


def service_vehicle(
    x: float,
    y: float,
    z: float,
    length: float,
    width: float,
    height: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    body = trimesh.creation.box(extents=(length, width, height))
    body.apply_translation([x, y, z + height / 2.0])
    body.visual.vertex_colors = np.tile(color, (len(body.vertices), 1))
    cabin = trimesh.creation.box(extents=(length * 0.42, width * 0.86, height * 0.68))
    cabin.apply_translation([x - length * 0.1, y, z + height * 0.83])
    cabin.visual.vertex_colors = np.tile(np.array([232, 235, 239, 255], dtype=np.uint8), (len(cabin.vertices), 1))
    return [body, cabin]


def facade_panel(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    color: np.ndarray,
) -> trimesh.Trimesh:
    panel = trimesh.creation.box(extents=(width, depth, height))
    panel.apply_translation([x, y, z + height / 2.0])
    return colorize(panel, color)


def stair_block(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    steps: int,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    for i in range(steps):
        step = trimesh.creation.box(extents=(width, depth / steps, 0.24))
        step.apply_translation([x, y - depth / 2.0 + (i + 0.5) * depth / steps, z + i * 0.24 + 0.12])
        step.visual.vertex_colors = np.tile(color, (len(step.vertices), 1))
        pieces.append(step)
    return pieces


def tunnel_arch(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    sides = [
        trimesh.creation.box(extents=(width * 0.16, depth, height)),
        trimesh.creation.box(extents=(width * 0.16, depth, height)),
    ]
    sides[0].apply_translation([x - width * 0.42, y, z + height / 2.0])
    sides[1].apply_translation([x + width * 0.42, y, z + height / 2.0])
    for side in sides:
        side.visual.vertex_colors = np.tile(color, (len(side.vertices), 1))
        pieces.append(side)
    arch = trimesh.creation.cylinder(radius=width * 0.34, height=depth, sections=32)
    arch.apply_transform(rotation_matrix(math.pi / 2.0, [1, 0, 0]))
    arch.apply_translation([x, y, z + height * 0.73])
    arch.visual.vertex_colors = np.tile(np.array([235, 236, 238, 255], dtype=np.uint8), (len(arch.vertices), 1))
    pieces.append(arch)
    lintel = trimesh.creation.box(extents=(width * 0.78, depth, height * 0.14))
    lintel.apply_translation([x, y, z + height * 0.95])
    lintel.visual.vertex_colors = np.tile(np.array([224, 228, 235, 255], dtype=np.uint8), (len(lintel.vertices), 1))
    pieces.append(lintel)
    return pieces


def field_sector_marker(
    x: float,
    y: float,
    z: float,
    length: float,
    width: float,
    color: np.ndarray,
) -> trimesh.Trimesh:
    marker = trimesh.creation.box(extents=(length, width, 0.08))
    marker.apply_translation([x, y, z + 0.04])
    return colorize(marker, color)


def lane_number_board(x: float, y: float, z: float, lane: int, color: np.ndarray) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    base = trimesh.creation.box(extents=(0.85, 0.42, 0.2))
    base.apply_translation([x, y, z + 0.1])
    base.visual.vertex_colors = np.tile(color, (len(base.vertices), 1))
    pieces.append(base)
    digit = trimesh.creation.box(extents=(0.12 + 0.02 * lane, 0.2, 0.55))
    digit.apply_translation([x - 0.1, y, z + 0.48])
    digit.visual.vertex_colors = np.tile(np.array([250, 248, 244, 255], dtype=np.uint8), (len(digit.vertices), 1))
    pieces.append(digit)
    accent = trimesh.creation.box(extents=(0.48, 0.06, 0.08))
    accent.apply_translation([x + 0.08, y, z + 0.57])
    accent.visual.vertex_colors = np.tile(np.array([220, 172, 72, 255], dtype=np.uint8), (len(accent.vertices), 1))
    pieces.append(accent)
    return pieces


def drain_grate_ring(rx: float, ry: float, z: float, count: int, color: np.ndarray) -> trimesh.Trimesh:
    pts = oval_points(rx, ry, count, z)
    pieces: list[trimesh.Trimesh] = []
    for i in range(count):
        j = (i + 1) % count
        grate = beam_box(pts[i], pts[j], 0.05, 0.03, color)
        pieces.append(grate)
    return trimesh.util.concatenate(pieces)


def long_jump_pit(x: float, y: float, z: float, length: float, width: float) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    runway = trimesh.creation.box(extents=(length, 1.25, 0.08))
    runway.apply_translation([x - length * 0.32, y, z + 0.04])
    runway.visual.vertex_colors = np.tile(np.array([219, 66, 46, 255], dtype=np.uint8), (len(runway.vertices), 1))
    pieces.append(runway)
    pit_sand = trimesh.creation.box(extents=(length * 0.48, width, 0.16))
    pit_sand.apply_translation([x + length * 0.15, y, z + 0.08])
    pit_sand.visual.vertex_colors = np.tile(np.array([214, 198, 148, 255], dtype=np.uint8), (len(pit_sand.vertices), 1))
    pieces.append(pit_sand)
    board = trimesh.creation.box(extents=(0.45, width * 0.9, 0.18))
    board.apply_translation([x - length * 0.08, y, z + 0.09])
    board.visual.vertex_colors = np.tile(np.array([245, 245, 246, 255], dtype=np.uint8), (len(board.vertices), 1))
    pieces.append(board)
    rake = trimesh.creation.box(extents=(0.12, width * 0.55, 0.44))
    rake.apply_translation([x + length * 0.28, y + width * 0.28, z + 0.22])
    rake.visual.vertex_colors = np.tile(np.array([92, 102, 114, 255], dtype=np.uint8), (len(rake.vertices), 1))
    pieces.append(rake)
    return pieces


def high_jump_mat(x: float, y: float, z: float) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    mat = trimesh.creation.box(extents=(7.6, 4.6, 0.86))
    mat.apply_translation([x, y, z + 0.43])
    mat.visual.vertex_colors = np.tile(np.array([24, 95, 79, 255], dtype=np.uint8), (len(mat.vertices), 1))
    pieces.append(mat)
    top = trimesh.creation.box(extents=(6.8, 3.8, 0.16))
    top.apply_translation([x, y, z + 0.94])
    top.visual.vertex_colors = np.tile(np.array([50, 160, 110, 255], dtype=np.uint8), (len(top.vertices), 1))
    pieces.append(top)
    upright_l = pole_tower(x - 4.1, y - 1.8, 2.4, 0.12, np.array([255, 255, 255, 255], dtype=np.uint8))
    upright_r = pole_tower(x + 4.1, y - 1.8, 2.4, 0.12, np.array([255, 255, 255, 255], dtype=np.uint8))
    pieces.extend([upright_l, upright_r])
    bar = beam_box(np.array([x - 3.8, y - 1.8, z + 2.26]), np.array([x + 3.8, y - 1.8, z + 2.26]), 0.05, 0.05, np.array([250, 246, 238, 255], dtype=np.uint8))
    pieces.append(bar)
    return pieces


def hurdle_row(x: float, y: float, z: float, count: int, spacing: float) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    for i in range(count):
        hx = x + i * spacing
        frame = trimesh.creation.box(extents=(0.45, 0.05, 0.9))
        frame.apply_translation([hx, y, z + 0.45])
        frame.visual.vertex_colors = np.tile(np.array([243, 244, 246, 255], dtype=np.uint8), (len(frame.vertices), 1))
        pieces.append(frame)
        foot = trimesh.creation.box(extents=(0.22, 0.26, 0.06))
        foot.apply_translation([hx, y - 0.06, z + 0.03])
        foot.visual.vertex_colors = np.tile(np.array([204, 210, 218, 255], dtype=np.uint8), (len(foot.vertices), 1))
        pieces.append(foot)
    return pieces


def water_pit(x: float, y: float, z: float, length: float, width: float) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    pit = trimesh.creation.box(extents=(length, width, 0.7))
    pit.apply_translation([x, y, z + 0.35])
    pit.visual.vertex_colors = np.tile(np.array([28, 74, 58, 255], dtype=np.uint8), (len(pit.vertices), 1))
    pieces.append(pit)
    water = trimesh.creation.box(extents=(length * 0.92, width * 0.88, 0.14))
    water.apply_translation([x - length * 0.02, y, z + 0.56])
    water.visual.vertex_colors = np.tile(np.array([72, 182, 224, 255], dtype=np.uint8), (len(water.vertices), 1))
    pieces.append(water)
    lip = trimesh.creation.box(extents=(length * 0.96, width * 0.98, 0.12))
    lip.apply_translation([x, y, z + 0.74])
    lip.visual.vertex_colors = np.tile(np.array([214, 218, 224, 255], dtype=np.uint8), (len(lip.vertices), 1))
    pieces.append(lip)
    barrier = trimesh.creation.box(extents=(0.26, width * 0.94, 1.2))
    barrier.apply_translation([x - length * 0.42, y, z + 1.18])
    barrier.visual.vertex_colors = np.tile(np.array([244, 246, 248, 255], dtype=np.uint8), (len(barrier.vertices), 1))
    pieces.append(barrier)
    return pieces


def discus_cage(x: float, y: float, z: float, radius: float, height: float) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    for ang in np.linspace(0.0, 2.0 * math.pi, 16, endpoint=False):
        px = x + math.cos(ang) * radius
        py = y + math.sin(ang) * radius
        post = pole_tower(px, py, height, 0.06, np.array([173, 180, 188, 255], dtype=np.uint8))
        pieces.append(post)
        net = beam_box(np.array([px, py, height * 0.78]), np.array([x, y, height * 0.78]), 0.025, 0.025, np.array([208, 216, 224, 255], dtype=np.uint8))
        pieces.append(net)
    ring = trimesh.creation.cylinder(radius=radius * 0.92, height=0.12, sections=40)
    ring.apply_translation([x, y, z + 0.08])
    ring.visual.vertex_colors = np.tile(np.array([232, 234, 238, 255], dtype=np.uint8), (len(ring.vertices), 1))
    pieces.append(ring)
    return pieces


def start_block_set(
    start_x: float,
    y: float,
    z: float,
    lane_count: int,
    direction: float,
) -> list[trimesh.Trimesh]:
    blocks: list[trimesh.Trimesh] = []
    lane_span = 43.2
    lane_step = lane_span / lane_count
    for lane in range(lane_count):
        lane_center = start_x + (lane - (lane_count - 1) / 2.0) * lane_step * direction
        base = trimesh.creation.box(extents=(1.6, 0.95, 0.28))
        base.apply_translation([lane_center, y, z + 0.14])
        base.visual.vertex_colors = np.tile(np.array([22, 28, 34, 255], dtype=np.uint8), (len(base.vertices), 1))
        blocks.append(base)
        wedge = trimesh.creation.box(extents=(0.82, 0.4, 0.46))
        wedge.apply_translation([lane_center - 0.28 * direction, y + 0.18, z + 0.31])
        wedge.apply_transform(rotation_matrix(math.radians(14.0 * direction), [0, 1, 0]))
        wedge.visual.vertex_colors = np.tile(np.array([245, 245, 246, 255], dtype=np.uint8), (len(wedge.vertices), 1))
        blocks.append(wedge)
        back_pad = trimesh.creation.box(extents=(1.4, 0.18, 0.14))
        back_pad.apply_translation([lane_center + 0.16 * direction, y - 0.34, z + 0.07])
        back_pad.visual.vertex_colors = np.tile(np.array([198, 204, 214, 255], dtype=np.uint8), (len(back_pad.vertices), 1))
        blocks.append(back_pad)
    return blocks


def city_tower(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
    body_color: np.ndarray,
    accent_color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    body = trimesh.creation.box(extents=(width, depth, height))
    body.apply_translation([x, y, z + height / 2.0])
    body.visual.vertex_colors = np.tile(body_color, (len(body.vertices), 1))
    pieces.append(body)
    crown = trimesh.creation.box(extents=(width * 0.72, depth * 0.72, height * 0.14))
    crown.apply_translation([x, y, z + height * 0.97])
    crown.visual.vertex_colors = np.tile(accent_color, (len(crown.vertices), 1))
    pieces.append(crown)
    for i, band_z in enumerate(np.linspace(0.14, 0.86, 5)):
        band = trimesh.creation.box(extents=(width * 0.86, depth * 0.04, height * 0.04))
        band.apply_translation([x, y + depth * 0.48, z + height * band_z])
        band.visual.vertex_colors = np.tile(np.array([244, 230, 176, 255], dtype=np.uint8), (len(band.vertices), 1))
        pieces.append(band)
        band2 = trimesh.creation.box(extents=(width * 0.86, depth * 0.04, height * 0.04))
        band2.apply_translation([x, y - depth * 0.48, z + height * (band_z + 0.02)])
        band2.visual.vertex_colors = np.tile(np.array([76, 86, 98, 255], dtype=np.uint8), (len(band2.vertices), 1))
        pieces.append(band2)
        if i % 2 == 0:
            inset = trimesh.creation.box(extents=(width * 0.12, depth * 0.06, height * 0.28))
            inset.apply_translation([x - width * 0.34, y, z + height * band_z])
            inset.visual.vertex_colors = np.tile(accent_color, (len(inset.vertices), 1))
            pieces.append(inset)
    return pieces


def concourse_bench(x: float, y: float, z: float, color: np.ndarray) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    seat = trimesh.creation.box(extents=(2.2, 0.34, 0.1))
    seat.apply_translation([x, y, z + 0.36])
    seat.visual.vertex_colors = np.tile(color, (len(seat.vertices), 1))
    pieces.append(seat)
    back = trimesh.creation.box(extents=(2.2, 0.1, 0.7))
    back.apply_translation([x, y - 0.11, z + 0.72])
    back.visual.vertex_colors = np.tile(np.array([135, 144, 154, 255], dtype=np.uint8), (len(back.vertices), 1))
    pieces.append(back)
    leg_l = pole_tower(x - 0.9, y, z + 0.36, 0.07, np.array([104, 112, 122, 255], dtype=np.uint8))
    leg_r = pole_tower(x + 0.9, y, z + 0.36, 0.07, np.array([104, 112, 122, 255], dtype=np.uint8))
    pieces.extend([leg_l, leg_r])
    return pieces


def concourse_bin(x: float, y: float, z: float, color: np.ndarray) -> trimesh.Trimesh:
    bin_body = trimesh.creation.cylinder(radius=0.18, height=0.58, sections=14)
    bin_body.apply_translation([x, y, z + 0.29])
    return colorize(bin_body, color)


def hammer_cage(
    x: float,
    y: float,
    z: float,
    radius: float,
    height: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    for ang in np.linspace(0.0, 2.0 * math.pi, 20, endpoint=False):
        px = x + math.cos(ang) * radius
        py = y + math.sin(ang) * radius
        post = pole_tower(px, py, height, 0.06, color)
        pieces.append(post)
        top = beam_box(np.array([px, py, height - 0.1]), np.array([x, y, height - 0.1]), 0.03, 0.03, color)
        pieces.append(top)
    gate = beam_box(np.array([x - radius, y, height * 0.15]), np.array([x + radius, y, height * 0.15]), 0.08, 0.08, color)
    pieces.append(gate)
    return pieces


def pole_vault_mat(
    x: float,
    y: float,
    z: float,
    width: float,
    depth: float,
    height: float,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    base = trimesh.creation.box(extents=(width, depth, height))
    base.apply_translation([x, y, z + height / 2.0])
    base.visual.vertex_colors = np.tile(np.array([40, 94, 64, 255], dtype=np.uint8), (len(base.vertices), 1))
    pieces.append(base)
    top = trimesh.creation.box(extents=(width * 0.88, depth * 0.78, height * 0.28))
    top.apply_translation([x, y, z + height * 0.8])
    top.visual.vertex_colors = np.tile(np.array([78, 156, 88, 255], dtype=np.uint8), (len(top.vertices), 1))
    pieces.append(top)
    runway = trimesh.creation.box(extents=(width * 2.1, 1.1, 0.12))
    runway.apply_translation([x - width * 1.45, y, z + 0.06])
    runway.visual.vertex_colors = np.tile(np.array([180, 52, 38, 255], dtype=np.uint8), (len(runway.vertices), 1))
    pieces.append(runway)
    return pieces


def vip_box_band(
    start_x: float,
    y: float,
    z: float,
    count: int,
    span: float,
    depth: float,
    height: float,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    for i, x in enumerate(np.linspace(start_x - span / 2.0, start_x + span / 2.0, count)):
        shell = trimesh.creation.box(extents=(span / count * 0.84, depth, height))
        shell.apply_translation([x, y, z + height / 2.0])
        shell.visual.vertex_colors = np.tile(color, (len(shell.vertices), 1))
        pieces.append(shell)
        glass = trimesh.creation.box(extents=(span / count * 0.74, depth * 0.18, height * 0.55))
        glass.apply_translation([x, y + depth * 0.41, z + height * 0.54])
        glass.visual.vertex_colors = np.tile(np.array([95, 158, 222, 255], dtype=np.uint8), (len(glass.vertices), 1))
        pieces.append(glass)
        rail = trimesh.creation.box(extents=(span / count * 0.82, depth * 0.08, 0.14))
        rail.apply_translation([x, y, z + height * 0.92])
        rail.visual.vertex_colors = np.tile(np.array([241, 242, 245, 255], dtype=np.uint8), (len(rail.vertices), 1))
        pieces.append(rail)
    return pieces


def light_strip(
    rx: float,
    ry: float,
    z: float,
    count: int,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    pts = oval_points(rx, ry, count, z)
    pieces: list[trimesh.Trimesh] = []
    for i in range(count):
        j = (i + 1) % count
        strip = beam_box(pts[i], pts[j], 0.08, 0.08, color)
        pieces.append(strip)
        bulb = trimesh.creation.icosphere(subdivisions=1, radius=0.11)
        bulb.apply_translation([pts[i][0], pts[i][1], z + 0.08])
        bulb.visual.vertex_colors = np.tile(np.array([255, 244, 220, 255], dtype=np.uint8), (len(bulb.vertices), 1))
        pieces.append(bulb)
    return pieces


def truss_bundle(
    rx: float,
    ry: float,
    z0: float,
    z1: float,
    segments: int,
    color: np.ndarray,
) -> list[trimesh.Trimesh]:
    outer0 = oval_points(rx, ry, segments, z0)
    outer1 = oval_points(rx * 0.96, ry * 0.96, segments, z1)
    pieces: list[trimesh.Trimesh] = []
    for i in range(segments):
        j = (i + 1) % segments
        pieces.append(beam_box(outer0[i], outer0[j], 0.14, 0.14, color))
        pieces.append(beam_box(outer1[i], outer1[j], 0.12, 0.12, color))
        pieces.append(beam_box(outer0[i], outer1[i], 0.12, 0.12, color))
        pieces.append(beam_box(outer0[i], outer1[j], 0.09, 0.09, color))
    return pieces


def flag_row(
    start_x: float,
    y: float,
    z: float,
    count: int,
    span: float,
) -> list[trimesh.Trimesh]:
    pieces: list[trimesh.Trimesh] = []
    colors = [
        np.array([0, 91, 187, 255], dtype=np.uint8),
        np.array([221, 0, 0, 255], dtype=np.uint8),
        np.array([0, 146, 70, 255], dtype=np.uint8),
        np.array([255, 177, 0, 255], dtype=np.uint8),
    ]
    for i, x in enumerate(np.linspace(start_x - span / 2.0, start_x + span / 2.0, count)):
        pole = pole_tower(x, y, 3.6, 0.08, np.array([233, 236, 241, 255], dtype=np.uint8))
        pieces.append(pole)
        flag = trimesh.creation.box(extents=(0.9, 0.05, 0.45))
        flag.apply_translation([x + 0.46, y, z + 3.1 + (i % 3) * 0.04])
        flag.apply_transform(rotation_matrix(math.pi / 9.0, [0, 0, 1]))
        flag.visual.vertex_colors = np.tile(colors[i % len(colors)], (len(flag.vertices), 1))
        pieces.append(flag)
    return pieces


def seat_cluster(
    rx: float,
    ry: float,
    z_base: float,
    count: int,
    seed: int,
    material_a: np.ndarray,
    material_b: np.ndarray,
) -> trimesh.Trimesh:
    rng = np.random.default_rng(seed)
    geoms: list[trimesh.Trimesh] = []
    for _ in range(count):
        angle = rng.uniform(0.0, 2.0 * math.pi)
        radius = rng.uniform(0.62, 1.0)
        x = math.cos(angle) * rx * radius
        y = math.sin(angle) * ry * radius
        z = z_base + rng.uniform(0.02, 0.45)
        size = rng.uniform(0.12, 0.24)
        box = trimesh.creation.box(extents=(size, size, size))
        box.apply_translation([x, y, z])
        box.visual.vertex_colors = np.tile(
            material_a if rng.random() > 0.42 else material_b,
            (len(box.vertices), 1),
        )
        geoms.append(box)
    return trimesh.util.concatenate(geoms)


def build_model() -> trimesh.Scene:
    scene = trimesh.Scene()

    # Base context.
    scene.add_geometry(
        oval_disc(170.0, 118.0, -0.25, -1.65, np.array([22, 28, 35, 255], dtype=np.uint8)),
        node_name="plaza",
    )
    scene.add_geometry(
        oval_disc(138.0, 95.0, -0.12, -0.58, CONCRETE),
        node_name="concourse",
    )
    scene.add_geometry(
        ring_rail(141.0, 97.0, 0.12, 256, np.array([171, 178, 187, 255], dtype=np.uint8)),
        node_name="outer_rail",
    )
    scene.add_geometry(
        ring_rail(126.0, 84.5, 1.9, 196, np.array([198, 204, 213, 255], dtype=np.uint8)),
        node_name="inner_rail",
    )

    # Infield and track.
    scene.add_geometry(
        oval_disc(58.0, 38.0, 0.08, -0.12, FIELD_COLOR),
        node_name="infield",
    )
    for idx, piece in enumerate(pole_vault_mat(-24.0, -26.0, 0.0, 10.0, 5.8, 1.2)):
        scene.add_geometry(piece, node_name=f"pole_vault_{idx}")
    for idx, piece in enumerate(long_jump_pit(18.0, -10.5, 0.0, 11.2, 7.4)):
        scene.add_geometry(piece, node_name=f"long_jump_{idx}")
    for idx, piece in enumerate(high_jump_mat(25.5, 12.5, 0.0)):
        scene.add_geometry(piece, node_name=f"high_jump_{idx}")
    for idx, piece in enumerate(hammer_cage(30.0, -18.0, 0.0, 6.0, 6.5, np.array([175, 182, 191, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"hammer_cage_{idx}")
    for idx, piece in enumerate(discus_cage(24.0, 20.0, 0.0, 7.8, 6.1)):
        scene.add_geometry(piece, node_name=f"discus_cage_{idx}")
    javelin_run = trimesh.creation.box(extents=(28.0, 0.9, 0.08))
    javelin_run.apply_translation([10.0, 22.0, 0.04])
    javelin_run.visual.vertex_colors = np.tile(np.array([219, 66, 46, 255], dtype=np.uint8), (len(javelin_run.vertices), 1))
    scene.add_geometry(javelin_run, node_name="javelin_runway")
    shot_ring = trimesh.creation.cylinder(radius=1.3, height=0.2, sections=32)
    shot_ring.apply_translation([-3.0, 6.0, 0.1])
    shot_ring.visual.vertex_colors = np.tile(np.array([230, 230, 232, 255], dtype=np.uint8), (len(shot_ring.vertices), 1))
    scene.add_geometry(shot_ring, node_name="shot_ring")
    for idx, piece in enumerate(water_pit(33.0, 24.0, 0.0, 9.0, 4.0)):
        scene.add_geometry(piece, node_name=f"water_pit_{idx}")
    scene.add_geometry(
        field_sector_marker(18.0, 20.0, 0.08, 20.0, 0.18, np.array([248, 224, 112, 255], dtype=np.uint8)),
        node_name="discus_sector_center",
    )
    scene.add_geometry(
        field_sector_marker(28.0, -2.0, 0.08, 24.0, 0.18, np.array([248, 224, 112, 255], dtype=np.uint8)),
        node_name="hammer_sector_center",
    )
    scene.add_geometry(
        field_sector_marker(6.0, 24.0, 0.08, 34.0, 0.18, np.array([248, 224, 112, 255], dtype=np.uint8)),
        node_name="javelin_sector_center",
    )
    scene.add_geometry(
        ring_mesh(80.0, 52.0, 58.0, 38.0, 0.06, 0.02, -0.18, -0.18, TRACK_COLOR),
        node_name="track",
    )
    scene.add_geometry(
        drain_grate_ring(81.0, 53.0, -0.02, 192, np.array([92, 98, 108, 255], dtype=np.uint8)),
        node_name="track_drain_outer",
    )
    scene.add_geometry(
        drain_grate_ring(57.0, 37.0, -0.03, 160, np.array([84, 90, 100, 255], dtype=np.uint8)),
        node_name="track_drain_inner",
    )

    lane_colors = [
        np.array([247, 243, 236, 255], dtype=np.uint8),
        np.array([242, 238, 229, 255], dtype=np.uint8),
    ]
    lane_count = 8
    outer_rx = 80.0
    outer_ry = 52.0
    inner_rx = 58.0
    inner_ry = 38.0
    lane_width_x = (outer_rx - inner_rx) / lane_count
    lane_width_y = (outer_ry - inner_ry) / lane_count
    for lane in range(1, lane_count):
        scene.add_geometry(
            ring_mesh(
                outer_rx - lane * lane_width_x,
                outer_ry - lane * lane_width_y,
                outer_rx - lane * lane_width_x - 0.18,
                outer_ry - lane * lane_width_y - 0.18,
                0.075,
                0.075,
                -0.16,
                -0.16,
                lane_colors[lane % 2],
                segments=240,
            ),
            node_name=f"lane_{lane}",
        )

    # Precise race markings on the home straight and curve.
    scene.add_geometry(track_marking(80.0, 52.0, 0.094, 0.08, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="track_mark_outer")
    scene.add_geometry(track_marking(58.0, 38.0, 0.086, 0.06, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="track_mark_inner")
    scene.add_geometry(track_marking(44.0, 30.0, 0.084, 0.04, np.array([247, 240, 230, 255], dtype=np.uint8), count=120), node_name="infield_mark_outer")
    scene.add_geometry(arch_block(0.0, 52.0, 0.16, 7.2, 0.16, 0.22, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="start_line_north")
    scene.add_geometry(arch_block(0.0, -52.0, 0.16, 7.2, 0.16, 0.22, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="start_line_south")
    scene.add_geometry(arch_block(80.0, 0.0, 0.16, 0.18, 7.1, 0.22, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="finish_east")
    scene.add_geometry(arch_block(-80.0, 0.0, 0.16, 0.18, 7.1, 0.22, np.array([255, 251, 245, 255], dtype=np.uint8)), node_name="finish_west")
    for lane_mark_x in (-46.5, -31.0, -15.5, 15.5, 31.0, 46.5):
        scene.add_geometry(
            arch_block(lane_mark_x, 9.5, 0.16, 0.18, 4.8, 0.18, np.array([255, 251, 245, 255], dtype=np.uint8)),
            node_name=f"start_marker_{lane_mark_x:+.1f}",
        )
    for i, x in enumerate(np.linspace(-61.0, 61.0, 12)):
        scene.add_geometry(
            arch_block(x, -14.0, 0.15, 0.12, 1.2, 0.15, np.array([255, 251, 245, 255], dtype=np.uint8)),
            node_name=f"finish_hash_{i}",
        )
    for idx, piece in enumerate(start_block_set(-48.0, 47.2, 0.03, 8, 1.0)):
        scene.add_geometry(piece, node_name=f"start_blocks_north_{idx}")
    for idx, piece in enumerate(start_block_set(-48.0, -47.2, 0.03, 8, -1.0)):
        scene.add_geometry(piece, node_name=f"start_blocks_south_{idx}")
    lane_board_positions = [(-49.5, 49.2), (-43.5, 49.2), (-37.5, 49.2), (-31.5, 49.2), (31.5, 49.2), (37.5, 49.2), (43.5, 49.2), (49.5, 49.2)]
    for lane, (x, y) in enumerate(lane_board_positions, start=1):
        for idx, piece in enumerate(lane_number_board(x, y, 0.12, lane, np.array([57, 64, 74, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"lane_board_north_{lane}_{idx}")
    lane_board_positions_s = [(-49.5, -49.2), (-43.5, -49.2), (-37.5, -49.2), (-31.5, -49.2), (31.5, -49.2), (37.5, -49.2), (43.5, -49.2), (49.5, -49.2)]
    for lane, (x, y) in enumerate(lane_board_positions_s, start=1):
        for idx, piece in enumerate(lane_number_board(x, y, 0.12, lane, np.array([57, 64, 74, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"lane_board_south_{lane}_{idx}")
    scene.add_geometry(
        field_sector_marker(-28.0, 0.0, 0.1, 32.0, 0.22, np.array([248, 224, 112, 255], dtype=np.uint8)),
        node_name="sector_crossbar",
    )
    scene.add_geometry(
        field_sector_marker(0.0, 18.0, 0.1, 24.0, 0.22, np.array([248, 224, 112, 255], dtype=np.uint8)),
        node_name="sector_centerline",
    )

    # Stadium bowl tiers.
    tier_specs = [
        (90.0, 60.0, 78.0, 50.0, 1.0, 0.32, CONCRETE),
        (104.0, 70.0, 90.0, 60.0, 3.65, 0.26, SEAT_DARK),
        (118.0, 80.0, 104.0, 70.0, 6.4, 0.24, SEAT_RED),
    ]
    for idx, (orx, ory, irx, iry, z_top, slope, color) in enumerate(tier_specs):
        scene.add_geometry(
            ring_mesh(orx, ory, irx, iry, z_top + slope, z_top, z_top - 1.6, z_top - 1.8, color),
            node_name=f"tier_{idx}",
        )
    for idx, x in enumerate(np.linspace(-84.0, 84.0, 7)):
        for j, piece in enumerate(stair_block(x, 63.0, 1.0, 4.4, 8.0, 8, np.array([124, 130, 138, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"tier_stairs_north_{idx}_{j}")
        for j, piece in enumerate(stair_block(x, -63.0, 1.0, 4.4, 8.0, 8, np.array([124, 130, 138, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"tier_stairs_south_{idx}_{j}")

    # Seats are laid out in deterministic rows so the bowl reads like a real arena.
    seat_rings = [
        (84.0, 55.0, 1.18, 180, 1.05, 0.52, 0.42, 31, [SEAT_DARK, SEAT_RED, STEEL_DARK]),
        (87.2, 57.2, 1.55, 190, 1.02, 0.50, 0.40, 33, [SEAT_RED, SEAT_DARK, STEEL]),
        (90.4, 59.4, 1.92, 200, 1.00, 0.49, 0.40, 35, [SEAT_DARK, STEEL_DARK, SEAT_RED]),
        (98.0, 65.0, 4.0, 220, 1.10, 0.55, 0.42, 41, [SEAT_RED, SEAT_DARK, STEEL_DARK, STEEL]),
        (101.6, 67.3, 4.4, 230, 1.08, 0.54, 0.42, 43, [SEAT_DARK, SEAT_RED, STEEL_DARK]),
        (105.2, 69.6, 4.8, 240, 1.06, 0.52, 0.41, 47, [SEAT_RED, SEAT_DARK, STEEL]),
        (111.0, 74.0, 7.0, 260, 1.16, 0.58, 0.46, 51, [SEAT_DARK, SEAT_RED, STEEL]),
        (114.8, 76.5, 7.4, 280, 1.14, 0.57, 0.46, 53, [SEAT_RED, SEAT_DARK, STEEL_DARK]),
    ]
    for idx, (rx, ry, z, count, seat_w, seat_d, seat_h, seed, colors) in enumerate(seat_rings):
        scene.add_geometry(
            seat_ring(rx, ry, z, count, seat_w, seat_d, seat_h, seed, colors),
            node_name=f"seats_{idx}",
        )
    crowd_bands = [
        (93.0, 61.5, 2.85, 28, 60),
        (99.0, 66.0, 4.95, 32, 66),
        (106.0, 71.0, 6.7, 36, 72),
        (113.0, 76.0, 8.8, 40, 78),
    ]
    crowd_colors = [
        np.array([182, 42, 52, 255], dtype=np.uint8),
        np.array([42, 84, 168, 255], dtype=np.uint8),
        np.array([232, 232, 236, 255], dtype=np.uint8),
        np.array([52, 58, 70, 255], dtype=np.uint8),
    ]
    for idx, (rx, ry, z, count, seed) in enumerate(crowd_bands):
        crowd = seat_cluster(rx, ry, z, count, seed, crowd_colors[idx % len(crowd_colors)], crowd_colors[(idx + 1) % len(crowd_colors)])
        scene.add_geometry(crowd, node_name=f"crowd_band_{idx}")
    for idx, x in enumerate(np.linspace(-112.0, 112.0, 11)):
        scene.add_geometry(
            banner_strip(x, 80.8, 8.0 + (idx % 2) * 0.2, 10.0, 0.36, 2.8, np.array([181, 36, 54, 255], dtype=np.uint8)),
            node_name=f"banner_top_{idx}",
        )
        scene.add_geometry(
            banner_strip(x, -80.8, 8.0 + (idx % 2) * 0.2, 10.0, 0.36, 2.8, np.array([238, 232, 224, 255], dtype=np.uint8)),
            node_name=f"banner_bottom_{idx}",
        )
    for idx, x in enumerate(np.linspace(-92.0, 92.0, 10)):
        for j, piece in enumerate(vip_box_band(x, 78.0, 9.8, 1, 15.0, 6.2, 4.0, np.array([65, 74, 86, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"vip_north_{idx}_{j}")
        for j, piece in enumerate(vip_box_band(x, -78.0, 9.8, 1, 15.0, 6.2, 4.0, np.array([58, 66, 78, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"vip_south_{idx}_{j}")
    for idx, x in enumerate(np.linspace(-102.0, 102.0, 13)):
        scene.add_geometry(
            facade_panel(x, 86.8, 10.0, 8.4, 0.24, 4.8, np.array([138, 146, 156, 255], dtype=np.uint8)),
            node_name=f"facade_north_{idx}",
        )
        scene.add_geometry(
            facade_panel(x, -86.8, 10.0, 8.4, 0.24, 4.8, np.array([138, 146, 156, 255], dtype=np.uint8)),
            node_name=f"facade_south_{idx}",
        )
    vomitory_specs = [
        (-88.0, 54.0, 1.2, 10.0, 4.8, 5.8),
        (-52.0, 58.0, 1.2, 10.0, 4.8, 5.8),
        (-16.0, 60.0, 1.2, 10.0, 4.8, 5.8),
        (16.0, 60.0, 1.2, 10.0, 4.8, 5.8),
        (52.0, 58.0, 1.2, 10.0, 4.8, 5.8),
        (88.0, 54.0, 1.2, 10.0, 4.8, 5.8),
        (-88.0, -54.0, 1.2, 10.0, 4.8, 5.8),
        (-52.0, -58.0, 1.2, 10.0, 4.8, 5.8),
        (-16.0, -60.0, 1.2, 10.0, 4.8, 5.8),
        (16.0, -60.0, 1.2, 10.0, 4.8, 5.8),
        (52.0, -58.0, 1.2, 10.0, 4.8, 5.8),
        (88.0, -54.0, 1.2, 10.0, 4.8, 5.8),
    ]
    for idx, (x, y, z, w, d, h) in enumerate(vomitory_specs):
        for j, piece in enumerate(tunnel_arch(x, y, z, w, d, h, np.array([128, 136, 146, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"vomitory_{idx}_{j}")

    # Outer nest shell with crossed beams.
    shell_low = 124.0
    shell_high = 140.0
    shell_low_ry = 84.0
    shell_high_ry = 92.0
    segments = 96
    low_loop = oval_points(shell_low, shell_low_ry, segments, 7.8)
    high_loop = oval_points(shell_high, shell_high_ry, segments, 15.0)
    for i in range(segments):
        j = (i + 1) % segments
        scene.add_geometry(beam_box(low_loop[i], low_loop[j], 0.62, 0.62, STEEL_DARK), node_name=f"shell_low_{i}")
        scene.add_geometry(beam_box(high_loop[i], high_loop[j], 0.48, 0.48, STEEL), node_name=f"shell_high_{i}")
        scene.add_geometry(beam_box(low_loop[i], high_loop[(i + 17) % segments], 0.55, 0.55, STEEL), node_name=f"shell_cross_a_{i}")
        scene.add_geometry(beam_box(low_loop[i], high_loop[(i - 17) % segments], 0.55, 0.55, STEEL_DARK), node_name=f"shell_cross_b_{i}")
        if i % 3 == 0:
            scene.add_geometry(beam_box(low_loop[i], high_loop[i], 0.28, 0.28, LIGHTS), node_name=f"shell_upright_{i}")

    # Roof membrane rings give the Bird's Nest silhouette more depth.
    scene.add_geometry(
        ring_mesh(146.0, 98.0, 132.0, 88.0, 16.2, 15.4, 15.0, 14.8, np.array([202, 208, 218, 255], dtype=np.uint8), segments=128),
        node_name="roof_membrane",
    )
    scene.add_geometry(
        ring_mesh(134.0, 90.0, 126.0, 84.0, 14.1, 13.7, 13.4, 13.1, np.array([184, 190, 200, 255], dtype=np.uint8), segments=128),
        node_name="roof_inner_ring",
    )
    scene.add_geometry(
        ring_mesh(128.0, 86.0, 120.0, 80.0, 11.4, 11.0, 10.6, 10.2, np.array([146, 154, 167, 255], dtype=np.uint8), segments=128),
        node_name="roof_support_ring",
    )
    for idx, piece in enumerate(light_strip(130.0, 88.0, 15.75, 112, np.array([255, 248, 224, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"roof_light_{idx}")
    for idx, piece in enumerate(truss_bundle(142.0, 95.0, 14.5, 18.8, 40, np.array([170, 178, 188, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"roof_truss_outer_{idx}")
    for idx, piece in enumerate(truss_bundle(126.5, 84.5, 11.5, 14.7, 40, np.array([132, 141, 154, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"roof_truss_inner_{idx}")
    for idx, angle in enumerate(np.linspace(0.0, 2.0 * math.pi, 24, endpoint=False)):
        x0 = math.cos(angle) * 120.0
        y0 = math.sin(angle) * 82.0
        x1 = math.cos(angle) * 136.0
        y1 = math.sin(angle) * 92.0
        scene.add_geometry(
            beam_box(np.array([x0, y0, 12.5]), np.array([x1, y1, 15.2]), 0.12, 0.12, np.array([184, 192, 202, 255], dtype=np.uint8)),
            node_name=f"roof_cable_{idx}",
        )

    # Four floodlight masts.
    mast_positions = [
        (152.0, 92.0),
        (-152.0, 92.0),
        (152.0, -92.0),
        (-152.0, -92.0),
    ]
    for i, (x, y) in enumerate(mast_positions):
        scene.add_geometry(pole_tower(x, y, 23.0, 1.6, LIGHTS), node_name=f"mast_{i}")
        for j, dz in enumerate([20.5, 21.7, 22.8, 23.7]):
            lamp = trimesh.creation.box(extents=(5.4, 1.2, 0.9))
            lamp.apply_translation([x, y, dz])
            lamp.visual.vertex_colors = np.tile(LIGHTS, (len(lamp.vertices), 1))
            scene.add_geometry(lamp, node_name=f"lamp_{i}_{j}")
        cap = trimesh.creation.cylinder(radius=1.0, height=0.7, sections=28)
        cap.apply_translation([x, y, 24.1])
        cap.visual.vertex_colors = np.tile(np.array([255, 246, 214, 255], dtype=np.uint8), (len(cap.vertices), 1))
        scene.add_geometry(cap, node_name=f"mast_cap_{i}")
    for idx, piece in enumerate(flag_row(-96.0, 118.0, 0.0, 9, 136.0)):
        scene.add_geometry(piece, node_name=f"flags_north_{idx}")
    for idx, piece in enumerate(flag_row(-96.0, -118.0, 0.0, 9, 136.0)):
        scene.add_geometry(piece, node_name=f"flags_south_{idx}")

    # Scoreboard / finishing structure.
    board = trimesh.creation.box(extents=(26.0, 7.0, 8.0))
    board.apply_translation([0.0, -98.0, 13.0])
    board.visual.vertex_colors = np.tile(np.array([17, 24, 38, 255], dtype=np.uint8), (len(board.vertices), 1))
    scene.add_geometry(board, node_name="scoreboard")
    board_light = trimesh.creation.box(extents=(24.0, 0.7, 4.0))
    board_light.apply_translation([0.0, -94.8, 14.2])
    board_light.visual.vertex_colors = np.tile(np.array([255, 190, 120, 255], dtype=np.uint8), (len(board_light.vertices), 1))
    scene.add_geometry(board_light, node_name="scoreboard_light")

    # Central cauldron / light ring.
    cauldron = trimesh.creation.cylinder(radius=2.4, height=5.0, sections=48)
    cauldron.apply_translation([0.0, 0.0, 18.0])
    cauldron.visual.vertex_colors = np.tile(np.array([238, 198, 82, 255], dtype=np.uint8), (len(cauldron.vertices), 1))
    scene.add_geometry(cauldron, node_name="cauldron")
    flame = trimesh.creation.icosphere(subdivisions=2, radius=1.5)
    flame.apply_translation([0.0, 0.0, 21.7])
    flame.visual.vertex_colors = np.tile(np.array([255, 160, 72, 255], dtype=np.uint8), (len(flame.vertices), 1))
    scene.add_geometry(flame, node_name="cauldron_flame")
    for idx, (dx, dy) in enumerate([(3.4, 0.0), (-3.4, 0.0), (0.0, 3.4), (0.0, -3.4)]):
        pedestal = trimesh.creation.cylinder(radius=0.5, height=2.1, sections=18)
        pedestal.apply_translation([dx, dy, 19.05])
        pedestal.visual.vertex_colors = np.tile(np.array([255, 180, 76, 255], dtype=np.uint8), (len(pedestal.vertices), 1))
        scene.add_geometry(pedestal, node_name=f"cauldron_pedestal_{idx}")

    # Edge rail and tiny supports to sharpen the silhouette.
    support_positions = np.linspace(0.0, 2.0 * math.pi, 32, endpoint=False)
    for i, angle in enumerate(support_positions):
        x = math.cos(angle) * 126.5
        y = math.sin(angle) * 85.5
        scene.add_geometry(pole_tower(x, y, 9.0, 0.6, STEEL_DARK), node_name=f"support_{i}")
        scene.add_geometry(
            beam_box(np.array([x, y, 2.4]), np.array([x * 0.92, y * 0.92, 10.2]), 0.12, 0.12, STEEL),
            node_name=f"support_arm_{i}",
        )
        if i % 4 == 0:
            scene.add_geometry(
                beam_box(np.array([x, y, 8.6]), np.array([x * 0.86, y * 0.86, 14.2]), 0.14, 0.14, STEEL),
                node_name=f"support_brace_{i}",
            )

    # Outer access plazas and tunnel blocks break up the silhouette and sell scale.
    plaza_blocks = [
        (0.0, 122.0, 0.0, 44.0, 10.0, 0.9, CONCRETE),
        (0.0, -122.0, 0.0, 44.0, 10.0, 0.9, CONCRETE),
        (124.0, 0.0, 0.0, 10.0, 44.0, 0.9, CONCRETE),
        (-124.0, 0.0, 0.0, 10.0, 44.0, 0.9, CONCRETE),
    ]
    for i, (x, y, z, w, d, h, color) in enumerate(plaza_blocks):
        scene.add_geometry(arch_block(x, y, z, w, d, h, color), node_name=f"plaza_block_{i}")
        led = trimesh.creation.box(extents=(w * 0.78, d * 0.10, 0.16))
        led.apply_translation([x, y, 1.12])
        led.visual.vertex_colors = np.tile(np.array([255, 207, 106, 255], dtype=np.uint8), (len(led.vertices), 1))
        scene.add_geometry(led, node_name=f"plaza_led_{i}")
        for j in range(6):
            ramp = arch_block(x + (j - 2.5) * 3.8, y * 0.92, 0.0, 1.7, 3.2, 0.45, np.array([96, 104, 116, 255], dtype=np.uint8))
            scene.add_geometry(ramp, node_name=f"service_ramp_{i}_{j}")
        canopy = arch_block(x, y * 0.98, 3.2, w * 0.82, d * 0.55, 0.42, np.array([186, 194, 205, 255], dtype=np.uint8))
        scene.add_geometry(canopy, node_name=f"plaza_canopy_{i}")
        for j in range(5):
            light_pod = trimesh.creation.cylinder(radius=0.18, height=1.2, sections=12)
            light_pod.apply_translation([x + (j - 2) * 5.4, y * 0.99, 4.0])
            light_pod.visual.vertex_colors = np.tile(np.array([255, 243, 204, 255], dtype=np.uint8), (len(light_pod.vertices), 1))
            scene.add_geometry(light_pod, node_name=f"canopy_light_{i}_{j}")

    # Main spectator entrances with stairs and turnstiles.
    entrance_specs = [
        (0.0, 146.0, 0.0, 34.0, 14.0, 9.0, 11),
        (0.0, -146.0, 0.0, 34.0, 14.0, 9.0, 13),
        (146.0, 0.0, 0.0, 14.0, 34.0, 9.0, 15),
        (-146.0, 0.0, 0.0, 14.0, 34.0, 9.0, 17),
    ]
    for idx, (x, y, z, w, d, h, seed) in enumerate(entrance_specs):
        tunnel_piece_color = np.array([120, 128, 138, 255], dtype=np.uint8)
        for j, piece in enumerate(tunnel_arch(x, y * 0.91, 0.0, w * 0.62, d * 0.62, h * 0.88, tunnel_piece_color)):
            scene.add_geometry(piece, node_name=f"tunnel_arch_{idx}_{j}")
        for j, piece in enumerate(entrance_portal(x, y, z, w, d, h, np.array([118, 126, 138, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"entrance_portal_{idx}_{j}")
        for j, step in enumerate(stepped_stairs(x, y * 0.94, 0.0, w * 0.72, 9.5, 4.8, 8, np.array([146, 152, 161, 255], dtype=np.uint8))):
            scene.add_geometry(step, node_name=f"entrance_stairs_{idx}_{j}")
        for j, piece in enumerate(turnstile_bank(x, y * 0.84, 0.15, 8, 11.5, np.array([84, 92, 104, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"turnstile_{idx}_{j}")
        for j, piece in enumerate(sponsor_pylon(x - 12.0, y * 0.81, 0.0, 8.4, 1.1, np.array([179, 38, 55, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"sponsor_left_{idx}_{j}")
        for j, piece in enumerate(sponsor_pylon(x + 12.0, y * 0.81, 0.0, 8.4, 1.1, np.array([40, 90, 180, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"sponsor_right_{idx}_{j}")

    # Service and broadcast vehicles around the perimeter.
    vehicle_specs = [
        (-118.0, 124.0, 0.0, 8.0, 2.6, 2.6, np.array([226, 232, 238, 255], dtype=np.uint8)),
        (-104.0, 124.0, 0.0, 10.5, 2.8, 3.0, np.array([186, 194, 205, 255], dtype=np.uint8)),
        (112.0, -124.0, 0.0, 9.8, 2.7, 2.8, np.array([240, 184, 52, 255], dtype=np.uint8)),
        (130.0, -118.0, 0.0, 7.6, 2.5, 2.4, np.array([66, 112, 196, 255], dtype=np.uint8)),
        (-134.0, -116.0, 0.0, 12.0, 3.0, 3.2, np.array([54, 60, 72, 255], dtype=np.uint8)),
    ]
    for idx, (x, y, z, l, w, h, color) in enumerate(vehicle_specs):
        for j, piece in enumerate(service_vehicle(x, y, z, l, w, h, color)):
            scene.add_geometry(piece, node_name=f"vehicle_{idx}_{j}")

    # Broad entrance plazas and broadcast decks.
    deck_specs = [
        (0.0, 156.0, 0.0, 32.0, 12.0, 1.6, np.array([193, 198, 206, 255], dtype=np.uint8)),
        (0.0, -156.0, 0.0, 32.0, 12.0, 1.6, np.array([193, 198, 206, 255], dtype=np.uint8)),
        (156.0, 0.0, 0.0, 12.0, 32.0, 1.6, np.array([193, 198, 206, 255], dtype=np.uint8)),
        (-156.0, 0.0, 0.0, 12.0, 32.0, 1.6, np.array([193, 198, 206, 255], dtype=np.uint8)),
    ]
    for idx, (x, y, z, w, d, h, color) in enumerate(deck_specs):
        scene.add_geometry(arch_block(x, y, z, w, d, h, color), node_name=f"deck_{idx}")
        scene.add_geometry(arch_block(x, y, 1.75, w * 0.86, d * 0.86, 0.35, np.array([255, 214, 92, 255], dtype=np.uint8)), node_name=f"deck_trim_{idx}")
        for j in range(4):
            pole_x = x + (j - 1.5) * (w * 0.14)
            pole_y = y + (j - 1.5) * (d * 0.14)
            scene.add_geometry(pole_tower(pole_x, pole_y, 4.8 + (j % 2) * 0.6, 0.18, LIGHTS), node_name=f"deck_pole_{idx}_{j}")
            scene.add_geometry(
                beam_box(
                    np.array([pole_x, pole_y, 4.8]),
                    np.array([pole_x, pole_y, 7.4]),
                    0.06,
                    0.06,
                    LIGHTS,
                ),
                node_name=f"deck_rail_{idx}_{j}",
            )

    # Landscaped perimeter to ground the stadium in an actual venue setting.
    tree_positions = [
        (-164.0, 102.0),
        (-150.0, 116.0),
        (-132.0, 104.0),
        (132.0, 104.0),
        (150.0, 116.0),
        (164.0, 102.0),
        (-162.0, -102.0),
        (-148.0, -118.0),
        (-130.0, -104.0),
        (130.0, -104.0),
        (148.0, -118.0),
        (162.0, -102.0),
    ]
    for i, (x, y) in enumerate(tree_positions):
        for geom in tree_cluster(x, y, 4.8 + (i % 3) * 0.35, 2.6 + (i % 2) * 0.35, 100 + i):
            scene.add_geometry(geom, node_name=f"tree_{i}")
    hedge_positions = np.linspace(-96.0, 96.0, 9)
    for i, x in enumerate(hedge_positions):
        hedge = trimesh.creation.box(extents=(8.0, 1.1, 0.65))
        hedge.apply_translation([x, 140.5, 0.28])
        hedge.visual.vertex_colors = np.tile(np.array([55, 92, 58, 255], dtype=np.uint8), (len(hedge.vertices), 1))
        scene.add_geometry(hedge, node_name=f"hedge_north_{i}")
        hedge2 = trimesh.creation.box(extents=(8.0, 1.1, 0.65))
        hedge2.apply_translation([x, -140.5, 0.28])
        hedge2.visual.vertex_colors = np.tile(np.array([55, 92, 58, 255], dtype=np.uint8), (len(hedge2.vertices), 1))
        scene.add_geometry(hedge2, node_name=f"hedge_south_{i}")
    for idx, x in enumerate(np.linspace(-112.0, 112.0, 10)):
        bollard = trimesh.creation.cylinder(radius=0.08, height=0.9, sections=10)
        bollard.apply_translation([x, 144.0, 0.45])
        bollard.visual.vertex_colors = np.tile(np.array([98, 104, 114, 255], dtype=np.uint8), (len(bollard.vertices), 1))
        scene.add_geometry(bollard, node_name=f"bollard_north_{idx}")
        bollard2 = trimesh.creation.cylinder(radius=0.08, height=0.9, sections=10)
        bollard2.apply_translation([x, -144.0, 0.45])
        bollard2.visual.vertex_colors = np.tile(np.array([98, 104, 114, 255], dtype=np.uint8), (len(bollard2.vertices), 1))
        scene.add_geometry(bollard2, node_name=f"bollard_south_{idx}")

    # Parking and access road geometry for scale.
    road = oval_disc(190.0, 132.0, -0.32, -1.02, np.array([40, 44, 52, 255], dtype=np.uint8))
    scene.add_geometry(road, node_name="outer_road")
    for i, x in enumerate(np.linspace(-146.0, 146.0, 15)):
        scene.add_geometry(
            arch_block(x, 126.0, -0.04, 4.0, 9.0, 0.08, np.array([255, 220, 92, 255], dtype=np.uint8)),
            node_name=f"parking_mark_north_{i}",
        )
        scene.add_geometry(
            arch_block(x, -126.0, -0.04, 4.0, 9.0, 0.08, np.array([255, 220, 92, 255], dtype=np.uint8)),
            node_name=f"parking_mark_south_{i}",
        )
    for idx, x in enumerate(np.linspace(-136.0, 136.0, 18)):
        lane = arch_block(x, 134.0, -0.01, 2.2, 4.0, 0.04, np.array([230, 231, 234, 255], dtype=np.uint8))
        scene.add_geometry(lane, node_name=f"north_parking_lot_{idx}")
        lane2 = arch_block(x, -134.0, -0.01, 2.2, 4.0, 0.04, np.array([230, 231, 234, 255], dtype=np.uint8))
        scene.add_geometry(lane2, node_name=f"south_parking_lot_{idx}")
    for idx, x in enumerate(np.linspace(-92.0, 92.0, 6)):
        for j, piece in enumerate(vip_box_band(x, 96.0, 14.2, 1, 18.0, 10.0, 3.2, np.array([48, 58, 74, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"vip_bridge_north_{idx}_{j}")
        for j, piece in enumerate(vip_box_band(x, -96.0, 14.2, 1, 18.0, 10.0, 3.2, np.array([52, 62, 78, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"vip_bridge_south_{idx}_{j}")
    for idx, x in enumerate(np.linspace(-88.0, 88.0, 8)):
        scene.add_geometry(
            arch_block(x, 118.5, 0.0, 8.0, 2.2, 0.6, np.array([41, 46, 54, 255], dtype=np.uint8)),
            node_name=f"service_plinth_north_{idx}",
        )
        scene.add_geometry(
            arch_block(x, -118.5, 0.0, 8.0, 2.2, 0.6, np.array([41, 46, 54, 255], dtype=np.uint8)),
            node_name=f"service_plinth_south_{idx}",
        )

    # Olympic signage and rings.
    for i, ring in enumerate(olympic_ring_set(-70.0, 101.5, 12.2, 1.8)):
        scene.add_geometry(ring, node_name=f"olympic_ring_{i}")
    for i, ring in enumerate(olympic_ring_set(70.0, 101.5, 12.2, 1.8)):
        scene.add_geometry(ring, node_name=f"olympic_ring_mirror_{i}")
    for i, x in enumerate(np.linspace(-52.0, 52.0, 7)):
        scene.add_geometry(
            banner_strip(x, 108.2, 10.0, 10.0, 0.18, 1.6, np.array([245, 227, 188, 255], dtype=np.uint8)),
            node_name=f"signage_{i}",
        )
        scene.add_geometry(
            banner_strip(x, -108.2, 10.0, 10.0, 0.18, 1.6, np.array([240, 248, 252, 255], dtype=np.uint8)),
            node_name=f"signage_mirror_{i}",
        )
    for idx, piece in enumerate(entrance_portal(0.0, 38.0, 0.0, 26.0, 9.0, 8.0, np.array([126, 132, 144, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"hero_portal_{idx}")
    for idx, piece in enumerate(flag_row(-32.0, 31.0, 0.0, 5, 48.0)):
        scene.add_geometry(piece, node_name=f"hero_flags_{idx}")
    for idx, piece in enumerate(olympic_ring_set(0.0, 22.0, 1.8, 2.2)):
        scene.add_geometry(piece, node_name=f"plaza_ring_{idx}")

    # Broadcast cranes and camera masts make the venue feel used for major competition.
    crane_positions = [(-96.0, 90.0), (96.0, 90.0), (-96.0, -90.0), (96.0, -90.0)]
    for idx, (x, y) in enumerate(crane_positions):
        mast = pole_tower(x, y, 13.5, 0.45, np.array([255, 207, 92, 255], dtype=np.uint8))
        scene.add_geometry(mast, node_name=f"crane_mast_{idx}")
        arm = beam_box(np.array([x, y, 13.1]), np.array([x * 0.72, y * 0.72, 15.6]), 0.13, 0.13, np.array([255, 207, 92, 255], dtype=np.uint8))
        scene.add_geometry(arm, node_name=f"crane_arm_{idx}")
        camera = trimesh.creation.box(extents=(0.6, 0.6, 0.4))
        camera.apply_translation([x * 0.86, y * 0.86, 15.95])
        camera.visual.vertex_colors = np.tile(np.array([32, 36, 44, 255], dtype=np.uint8), (len(camera.vertices), 1))
        scene.add_geometry(camera, node_name=f"crane_camera_{idx}")

    # Central plaza water feature and ceremony space.
    for idx, angle in enumerate(np.linspace(0.0, 2.0 * math.pi, 24, endpoint=False)):
        fx = math.cos(angle) * 18.0
        fy = math.sin(angle) * 10.5
        basin = trimesh.creation.cylinder(radius=0.55, height=0.18, sections=20)
        basin.apply_translation([fx, fy, 0.09])
        basin.visual.vertex_colors = np.tile(np.array([88, 102, 118, 255], dtype=np.uint8), (len(basin.vertices), 1))
        scene.add_geometry(basin, node_name=f"fountain_basin_{idx}")
        jet = trimesh.creation.cylinder(radius=0.05, height=2.3, sections=8)
        jet.apply_translation([fx, fy, 1.33])
        jet.visual.vertex_colors = np.tile(np.array([174, 220, 255, 255], dtype=np.uint8), (len(jet.vertices), 1))
        scene.add_geometry(jet, node_name=f"fountain_jet_{idx}")
    ceremony_plinth = trimesh.creation.box(extents=(14.0, 6.0, 0.8))
    ceremony_plinth.apply_translation([0.0, 0.0, 0.4])
    ceremony_plinth.visual.vertex_colors = np.tile(np.array([214, 218, 224, 255], dtype=np.uint8), (len(ceremony_plinth.vertices), 1))
    scene.add_geometry(ceremony_plinth, node_name="ceremony_plinth")
    for idx, piece in enumerate(sponsor_pylon(-8.0, -4.2, 0.8, 5.0, 0.8, np.array([179, 38, 55, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"ceremony_pylon_l_{idx}")
    for idx, piece in enumerate(sponsor_pylon(8.0, -4.2, 0.8, 5.0, 0.8, np.array([40, 90, 180, 255], dtype=np.uint8))):
        scene.add_geometry(piece, node_name=f"ceremony_pylon_r_{idx}")
    for idx, x in enumerate(np.linspace(-72.0, 72.0, 8)):
        for j, piece in enumerate(concourse_bench(x, 123.8, 0.04, np.array([205, 212, 220, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"bench_north_{idx}_{j}")
        for j, piece in enumerate(concourse_bench(x, -123.8, 0.04, np.array([205, 212, 220, 255], dtype=np.uint8))):
            scene.add_geometry(piece, node_name=f"bench_south_{idx}_{j}")
    for idx, x in enumerate(np.linspace(-100.0, 100.0, 12)):
        scene.add_geometry(concourse_bin(x, 132.0, 0.0, np.array([76, 128, 82, 255], dtype=np.uint8)), node_name=f"bin_north_{idx}")
        scene.add_geometry(concourse_bin(x, -132.0, 0.0, np.array([76, 128, 82, 255], dtype=np.uint8)), node_name=f"bin_south_{idx}")

    # Distant urban backdrop sells the venue as a real Olympic stadium in a city.
    skyline_specs = [
        (-210.0, 155.0, 0.0, 10.0, 8.0, 24.0, np.array([82, 92, 104, 255], dtype=np.uint8), np.array([122, 130, 140, 255], dtype=np.uint8)),
        (-188.0, 164.0, 0.0, 12.0, 10.0, 32.0, np.array([90, 100, 112, 255], dtype=np.uint8), np.array([140, 148, 158, 255], dtype=np.uint8)),
        (-164.0, 170.0, 0.0, 14.0, 11.0, 38.0, np.array([96, 106, 118, 255], dtype=np.uint8), np.array([150, 158, 168, 255], dtype=np.uint8)),
        (164.0, 170.0, 0.0, 14.0, 11.0, 38.0, np.array([96, 106, 118, 255], dtype=np.uint8), np.array([150, 158, 168, 255], dtype=np.uint8)),
        (188.0, 164.0, 0.0, 12.0, 10.0, 32.0, np.array([90, 100, 112, 255], dtype=np.uint8), np.array([140, 148, 158, 255], dtype=np.uint8)),
        (210.0, 155.0, 0.0, 10.0, 8.0, 24.0, np.array([82, 92, 104, 255], dtype=np.uint8), np.array([122, 130, 140, 255], dtype=np.uint8)),
        (-205.0, -154.0, 0.0, 12.0, 9.0, 27.0, np.array([78, 86, 98, 255], dtype=np.uint8), np.array([120, 128, 136, 255], dtype=np.uint8)),
        (-180.0, -168.0, 0.0, 15.0, 11.0, 35.0, np.array([92, 100, 114, 255], dtype=np.uint8), np.array([140, 148, 160, 255], dtype=np.uint8)),
        (180.0, -168.0, 0.0, 15.0, 11.0, 35.0, np.array([92, 100, 114, 255], dtype=np.uint8), np.array([140, 148, 160, 255], dtype=np.uint8)),
        (205.0, -154.0, 0.0, 12.0, 9.0, 27.0, np.array([78, 86, 98, 255], dtype=np.uint8), np.array([120, 128, 136, 255], dtype=np.uint8)),
    ]
    for idx, (x, y, z, w, d, h, body, accent) in enumerate(skyline_specs):
        for j, piece in enumerate(city_tower(x, y, z, w, d, h, body, accent)):
            scene.add_geometry(piece, node_name=f"skyline_{idx}_{j}")

    scene.metadata["name"] = "Beijing National Stadium"
    scene.metadata["author"] = "Codex procedural reconstruction"
    return scene


def main() -> None:
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    scene = build_model()
    glb = scene.export(file_type="glb")
    OUT_PATH.write_bytes(glb)
    print(f"Wrote {OUT_PATH} ({len(glb):,} bytes)")


if __name__ == "__main__":
    main()
