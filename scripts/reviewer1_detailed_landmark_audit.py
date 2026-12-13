#!/usr/bin/env python3
"""
Deep inspection of all landmark components, internal features, fillets, struts,
louvers, stairs, colonnades, rings, and retail volume.
"""

import bpy
import bmesh
import mathutils
import json
import math

def inspect_all():
    data = {}
    
    # 1. Main Stadium Inspection
    stadium = {}
    arches = bpy.data.objects.get("Stadium_Timber_Arches")
    caps = bpy.data.objects.get("Stadium_Arch_Titanium_Caps")
    etfe = bpy.data.objects.get("Stadium_ETFE_Canopy")
    seating = bpy.data.objects.get("Stadium_Seating_Bowl")
    track = bpy.data.objects.get("Stadium_Track")
    lanes = bpy.data.objects.get("Stadium_Lanes")
    
    stadium["arches"] = {
        "verts": len(arches.data.vertices), "polys": len(arches.data.polygons),
        "materials": [m.name for m in arches.data.materials if m],
        "dim": list(arches.dimensions)
    }
    stadium["caps"] = {
        "verts": len(caps.data.vertices), "polys": len(caps.data.polygons),
        "materials": [m.name for m in caps.data.materials if m],
        "dim": list(caps.dimensions)
    }
    stadium["etfe"] = {
        "verts": len(etfe.data.vertices), "polys": len(etfe.data.polygons),
        "materials": [m.name for m in etfe.data.materials if m],
        "dim": list(etfe.dimensions)
    }
    stadium["seating"] = {
        "verts": len(seating.data.vertices), "polys": len(seating.data.polygons),
        "materials": [m.name for m in seating.data.materials if m],
        "dim": list(seating.dimensions)
    }
    stadium["track"] = {
        "verts": len(track.data.vertices), "polys": len(track.data.polygons),
        "materials": [m.name for m in track.data.materials if m],
        "dim": list(track.dimensions)
    }
    stadium["lanes"] = {
        "verts": len(lanes.data.vertices), "polys": len(lanes.data.polygons),
        "materials": [m.name for m in lanes.data.materials if m],
        "dim": list(lanes.dimensions)
    }
    data["stadium"] = stadium

    # 2. Biomotion Lab Inspection
    lab = {}
    for name in ["Lab_Body_Shell", "Lab_Louvers", "Lab_Cyan_Signage", "Lab_Geodesic_Dome", "Lab_Dome_Frame", "Lab_Skybridge_Glass", "Lab_Skybridge_Trusses", "Lab_Storefront_Glass"]:
        obj = bpy.data.objects.get(name)
        if obj:
            lab[name] = {
                "verts": len(obj.data.vertices), "polys": len(obj.data.polygons),
                "materials": [m.name for m in obj.data.materials if m],
                "dim": list(obj.dimensions),
                "loc": list(obj.location)
            }
    data["biomotion_lab"] = lab

    # 3. Olympic Museum Inspection
    museum = {}
    for name in ["Museum_Colonnade", "Museum_Golden_Dome", "Museum_Grand_Stairs", "Museum_Olympic_Rings", "Museum_Vertical_LEDs", "Museum_Reflecting_Pool", "Museum_Cypress_Trees"]:
        obj = bpy.data.objects.get(name)
        if obj:
            museum[name] = {
                "verts": len(obj.data.vertices), "polys": len(obj.data.polygons),
                "materials": [m.name for m in obj.data.materials if m],
                "dim": list(obj.dimensions),
                "loc": list(obj.location)
            }
    data["olympic_museum"] = museum

    # 4. Adidas Innovation Hub / Shopping Mall
    mall = {}
    for name in ["Mall_Cantilever_Slabs", "Mall_Atrium_Glass", "Mall_Amber_Cove", "Mall_Cyan_Edge", "Mall_Brand_Signs"]:
        obj = bpy.data.objects.get(name)
        if obj:
            mall[name] = {
                "verts": len(obj.data.vertices), "polys": len(obj.data.polygons),
                "materials": [m.name for m in obj.data.materials if m],
                "dim": list(obj.dimensions),
                "loc": list(obj.location)
            }
    data["shopping_mall"] = mall

    # 5. Warmup Stadium Inspection
    warmup = {}
    for name in ["Warmup_Track", "Warmup_Lanes", "Warmup_Bleachers", "Warmup_Wing_Canopy", "Warmup_Telemetry_Totems", "Warmup_Telemetry_Glow", "Warmup_Athlete_Pavilion", "Warmup_Living_Roof"]:
        obj = bpy.data.objects.get(name)
        if obj:
            warmup[name] = {
                "verts": len(obj.data.vertices), "polys": len(obj.data.polygons),
                "materials": [m.name for m in obj.data.materials if m],
                "dim": list(obj.dimensions),
                "loc": list(obj.location)
            }
    data["warmup_stadium"] = warmup

    # 6. Check detailed geometry properties:
    # 6.1 Check seating tier steps
    # Count distinct Z levels in Seating Bowl
    seating_bm = bmesh.new()
    seating_bm.from_mesh(seating.data)
    z_coords = sorted(list(set(round(v.co.z, 2) for v in seating_bm.verts)))
    stadium["seating_distinct_z_levels"] = len(z_coords)
    stadium["seating_z_range"] = [min(z_coords), max(z_coords)]
    seating_bm.free()

    # 6.2 Check Colonnade Arches count / structure
    col_obj = bpy.data.objects.get("Museum_Colonnade")
    col_bm = bmesh.new()
    col_bm.from_mesh(col_obj.data)
    # Check bounds or sub-islands
    # find disconnected mesh islands
    islands = []
    visited = set()
    for face in col_bm.faces:
        if face in visited:
            continue
        island = []
        queue = [face]
        visited.add(face)
        while queue:
            curr = queue.pop()
            island.append(curr)
            for edge in curr.edges:
                for linked in edge.link_faces:
                    if linked not in visited:
                        visited.add(linked)
                        queue.append(linked)
        islands.append(island)
    museum["colonnade_mesh_islands_count"] = len(islands)
    col_bm.free()

    # 6.3 Check Grand Stairs steps
    stairs_obj = bpy.data.objects.get("Museum_Grand_Stairs")
    stairs_bm = bmesh.new()
    stairs_bm.from_mesh(stairs_obj.data)
    stairs_z = sorted(list(set(round(v.co.z, 2) for v in stairs_bm.verts)))
    museum["stairs_distinct_z_levels"] = len(stairs_z)
    museum["stairs_z_levels"] = stairs_z
    stairs_bm.free()

    # 6.4 Check Olympic rings
    rings_obj = bpy.data.objects.get("Museum_Olympic_Rings")
    rings_bm = bmesh.new()
    rings_bm.from_mesh(rings_obj.data)
    ring_islands = []
    visited = set()
    for face in rings_bm.faces:
        if face in visited:
            continue
        island = []
        queue = [face]
        visited.add(face)
        while queue:
            curr = queue.pop()
            island.append(curr)
            for edge in curr.edges:
                for linked in edge.link_faces:
                    if linked not in visited:
                        visited.add(linked)
                        queue.append(linked)
        ring_islands.append(island)
    museum["olympic_rings_islands_count"] = len(ring_islands)
    rings_bm.free()

    # 6.5 Check Mall Cantilever Projection
    mall_obj = bpy.data.objects.get("Mall_Cantilever_Slabs")
    data["mall_cantilever_dim"] = list(mall_obj.dimensions) if mall_obj else []

    # 6.6 Check Warmup Telemetry Totems
    totem_obj = bpy.data.objects.get("Warmup_Telemetry_Totems")
    data["warmup_totems_dim"] = list(totem_obj.dimensions) if totem_obj else []

    with open("/Users/pavelnovosad/Desktop/Test/.agents/teamwork_preview_reviewer_m1_r2_1/detailed_landmarks_audit.json", "w") as f:
        json.dump(data, f, indent=2)
    print("Detailed landmark audit JSON written.")

if __name__ == "__main__":
    inspect_all()
