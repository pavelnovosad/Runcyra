#!/usr/bin/env python3
"""
Empirical Stress Test Harness for Milestone 2 (Modular Low/Mid-Poly 3D Asset Creation in Blender)
Adversarial Verification Suite executed in Blender 5.1.2 headless mode.
"""

import sys
import os
import math
import json
import bpy
import bmesh
import mathutils

def run_stress_test():
    print("=" * 80)
    print("STARTING EMPIRICAL STRESS TEST FOR MILESTONE 2 3D ASSETS")
    print("=" * 80)

    # Ensure modular assets are generated in memory if running standalone
    if not bpy.data.collections.get("Building_MainStadium"):
        scripts_dir = os.path.dirname(os.path.abspath(__file__))
        if scripts_dir not in sys.path:
            sys.path.append(scripts_dir)
        from generate_modular_buildings import generate_all_modular_buildings
        from generate_park_props import generate_all_park_props
        generate_all_modular_buildings(save_blend=False)
        generate_all_park_props(save_blend=False)

    report = {
        "engine": bpy.app.version_string,
        "landmarks": {},
        "props_vegetation": {},
        "props_urban": {},
        "materials": {},
        "aabb_collisions": [],
        "summary": {
            "total_objects_tested": 0,
            "total_vertices": 0,
            "total_triangles": 0,
            "total_non_manifold_internal_edges": 0,
            "total_degenerate_faces": 0,
            "total_loose_verts": 0,
            "total_loose_edges": 0,
            "total_uv_missing_objects": 0,
            "total_material_unassigned_faces": 0,
            "total_ground_baseline_violations": 0,
            "total_transform_violations": 0,
            "total_aabb_collisions": 0,
            "verdict": "UNKNOWN"
        }
    }

    # 1. Inspect 13 Materials
    expected_materials = [
        "MAT_Concrete_White", "MAT_Titanium_Dark", "MAT_Glass_Azure", "MAT_Glass_Gold",
        "MAT_Tartan_Track", "MAT_Grass_Park", "MAT_Asphalt_Road", "MAT_Paver_Plaza",
        "MAT_Neon_Cyan", "MAT_Neon_Amber", "MAT_Wood_Bench", "MAT_Water_Pool", "MAT_Solar_Panel"
    ]

    print("\n--- [1/6] PBR MATERIAL SHADER INSPECTION ---")
    for mat_name in expected_materials:
        mat = bpy.data.materials.get(mat_name)
        mat_info = {"exists": mat is not None, "use_nodes": False, "principled_bsdf": False, "output_connected": False, "inputs": {}}
        if mat:
            mat_info["use_nodes"] = getattr(mat, "use_nodes", False)
            if mat.node_tree:
                bsdf = None
                output = None
                for n in mat.node_tree.nodes:
                    if n.type == 'BSDF_PRINCIPLED':
                        bsdf = n
                    elif n.type == 'OUTPUT_MATERIAL':
                        output = n
                
                mat_info["principled_bsdf"] = bsdf is not None
                if bsdf and output:
                    # check if bsdf output is connected to output surface
                    for link in mat.node_tree.links:
                        if link.from_node == bsdf and link.to_node == output and link.to_socket.name == 'Surface':
                            mat_info["output_connected"] = True
                            break
                    
                    # Record Principled BSDF inputs
                    for inp in bsdf.inputs:
                        if hasattr(inp, 'default_value'):
                            val = inp.default_value
                            if hasattr(val, '__iter__'):
                                mat_info["inputs"][inp.name] = [round(x, 4) for x in val]
                            elif isinstance(val, (int, float)):
                                mat_info["inputs"][inp.name] = round(val, 4)
        
        report["materials"][mat_name] = mat_info
        status_str = "OK" if (mat_info["exists"] and mat_info["use_nodes"] and mat_info["principled_bsdf"] and mat_info["output_connected"]) else "FAIL"
        print(f"  [{status_str}] Material: {mat_name} (Nodes: {mat_info['use_nodes']}, BSDF: {mat_info['principled_bsdf']}, OutputLinked: {mat_info['output_connected']})")

    # Helper function to analyze a single mesh object
    def analyze_mesh_object(obj):
        report["summary"]["total_objects_tested"] += 1
        mesh = obj.data
        bm = bmesh.new()
        bm.from_mesh(mesh)
        bm.verts.ensure_lookup_table()
        bm.edges.ensure_lookup_table()
        bm.faces.ensure_lookup_table()

        # Transform checks
        scale = list(obj.scale)
        scale_ok = all(abs(s - 1.0) < 1e-4 for s in scale)
        rot = [math.degrees(a) for a in obj.rotation_euler]
        rot_ok = all(abs(r) < 1e-3 for r in rot)

        if not scale_ok or not rot_ok:
            report["summary"]["total_transform_violations"] += 1

        # Geometry counts
        n_verts = len(bm.verts)
        n_edges = len(bm.edges)
        n_faces = len(bm.faces)
        n_tris = sum((len(f.verts) - 2) for f in bm.faces)
        report["summary"]["total_vertices"] += n_verts
        report["summary"]["total_triangles"] += n_tris

        # Loose geometry
        loose_verts = sum(1 for v in bm.verts if len(v.link_edges) == 0)
        loose_edges = sum(1 for e in bm.edges if len(e.link_faces) == 0)
        report["summary"]["total_loose_verts"] += loose_verts
        report["summary"]["total_loose_edges"] += loose_edges

        # Manifoldness
        # Internal non-manifold edges: edges shared by > 2 faces
        internal_non_manifold = sum(1 for e in bm.edges if len(e.link_faces) > 2)
        boundary_edges = sum(1 for e in bm.edges if len(e.link_faces) == 1)
        wire_edges = sum(1 for e in bm.edges if len(e.link_faces) == 0)
        non_manifold_verts = sum(1 for v in bm.verts if not v.is_manifold)
        report["summary"]["total_non_manifold_internal_edges"] += internal_non_manifold

        # Degenerate faces and zero-length edges
        degenerate_faces = 0
        zero_area_faces = 0
        nan_normals = 0
        for f in bm.faces:
            if f.calc_area() < 1e-7:
                zero_area_faces += 1
            if len(f.verts) < 3:
                degenerate_faces += 1
            norm = f.normal
            if math.isnan(norm.x) or math.isnan(norm.y) or math.isnan(norm.z):
                nan_normals += 1
        
        zero_length_edges = sum(1 for e in bm.edges if e.calc_length() < 1e-6)
        report["summary"]["total_degenerate_faces"] += (degenerate_faces + zero_area_faces)

        # UV layer checks
        uv_layer_count = len(mesh.uv_layers)
        has_uv = uv_layer_count > 0
        uv_bounds = {"u_min": None, "u_max": None, "v_min": None, "v_max": None}
        uv_nan_count = 0
        if has_uv:
            uv_layer = bm.loops.layers.uv.active
            if uv_layer:
                u_vals = []
                v_vals = []
                for f in bm.faces:
                    for l in f.loops:
                        uv = l[uv_layer].uv
                        if math.isnan(uv.x) or math.isnan(uv.y):
                            uv_nan_count += 1
                        else:
                            u_vals.append(uv.x)
                            v_vals.append(uv.y)
                if u_vals and v_vals:
                    uv_bounds = {
                        "u_min": round(min(u_vals), 4),
                        "u_max": round(max(u_vals), 4),
                        "v_min": round(min(v_vals), 4),
                        "v_max": round(max(v_vals), 4)
                    }
        else:
            report["summary"]["total_uv_missing_objects"] += 1

        # Material slot assignment
        mat_slots = [slot.name for slot in obj.material_slots]
        num_slots = len(mat_slots)
        unassigned_faces = 0
        invalid_mat_index_faces = 0
        for f in bm.faces:
            if num_slots == 0:
                unassigned_faces += 1
            elif f.material_index < 0 or f.material_index >= num_slots:
                invalid_mat_index_faces += 1
        
        report["summary"]["total_material_unassigned_faces"] += (unassigned_faces + invalid_mat_index_faces)

        # Bounding box in world coordinates
        bbox_world = [obj.matrix_world @ mathutils.Vector(corner) for corner in obj.bound_box]
        xs = [c.x for c in bbox_world]
        ys = [c.y for c in bbox_world]
        zs = [c.z for c in bbox_world]
        z_min = min(zs)
        z_max = max(zs)
        x_min = min(xs)
        x_max = max(xs)
        y_min = min(ys)
        y_max = max(ys)

        bm.free()

        return {
            "name": obj.name,
            "scale": scale,
            "scale_ok": scale_ok,
            "rotation_euler_deg": rot,
            "rotation_ok": rot_ok,
            "vertices": n_verts,
            "edges": n_edges,
            "faces": n_faces,
            "triangles": n_tris,
            "loose_verts": loose_verts,
            "loose_edges": loose_edges,
            "internal_non_manifold_edges": internal_non_manifold,
            "boundary_edges": boundary_edges,
            "wire_edges": wire_edges,
            "non_manifold_verts": non_manifold_verts,
            "degenerate_faces": degenerate_faces,
            "zero_area_faces": zero_area_faces,
            "zero_length_edges": zero_length_edges,
            "nan_normals": nan_normals,
            "uv_layers": uv_layer_count,
            "uv_bounds": uv_bounds,
            "uv_nan_count": uv_nan_count,
            "material_slots": mat_slots,
            "unassigned_faces": unassigned_faces,
            "invalid_mat_index_faces": invalid_mat_index_faces,
            "world_bbox": {
                "x_min": round(x_min, 4), "x_max": round(x_max, 4),
                "y_min": round(y_min, 4), "y_max": round(y_max, 4),
                "z_min": round(z_min, 4), "z_max": round(z_max, 4),
                "width": round(x_max - x_min, 4),
                "length": round(y_max - y_min, 4),
                "height": round(z_max - z_min, 4)
            }
        }

    # 2. Inspect 5 Landmarks
    landmarks = [
        ("Building_MainStadium", (0.0, 0.0), 10.0, (4000, 45000)),
        ("Building_WarmupStadium", (0.0, -150.0), 20.0, (4000, 45000)),
        ("Building_Lab", (0.0, 150.0), 20.0, (4000, 45000)),
        ("Building_Mall", (150.0, 0.0), 20.0, (4000, 45000)),
        ("Building_Museum", (-150.0, 0.0), 20.0, (4000, 45000)),
    ]

    print("\n--- [2/6] LANDMARK BUILDINGS GEOMETRY & TOPOLOGY STRESS TEST ---")
    landmark_bboxes = {}

    for l_name, target_pos, target_tol, tri_budget in landmarks:
        col = bpy.data.collections.get(l_name)
        root_obj = bpy.data.objects.get(l_name)
        objs = []
        if col:
            objs = [o for o in col.all_objects if o.type == 'MESH']
        elif root_obj:
            objs = [o for o in ([root_obj] + list(root_obj.children_recursive)) if o.type == 'MESH']
        
        l_info = {
            "exists": len(objs) > 0,
            "mesh_count": len(objs),
            "objects": [],
            "combined": {
                "vertices": 0,
                "triangles": 0,
                "internal_non_manifold": 0,
                "degenerate_faces": 0,
                "z_min": 1e9,
                "z_max": -1e9,
                "x_min": 1e9,
                "x_max": -1e9,
                "y_min": 1e9,
                "y_max": -1e9,
            },
            "ground_baseline_ok": False,
            "cardinal_ok": False,
            "tri_budget_ok": False
        }

        for obj in objs:
            res = analyze_mesh_object(obj)
            l_info["objects"].append(res)
            l_info["combined"]["vertices"] += res["vertices"]
            l_info["combined"]["triangles"] += res["triangles"]
            l_info["combined"]["internal_non_manifold"] += res["internal_non_manifold_edges"]
            l_info["combined"]["degenerate_faces"] += (res["degenerate_faces"] + res["zero_area_faces"])
            
            bbox = res["world_bbox"]
            l_info["combined"]["x_min"] = min(l_info["combined"]["x_min"], bbox["x_min"])
            l_info["combined"]["x_max"] = max(l_info["combined"]["x_max"], bbox["x_max"])
            l_info["combined"]["y_min"] = min(l_info["combined"]["y_min"], bbox["y_min"])
            l_info["combined"]["y_max"] = max(l_info["combined"]["y_max"], bbox["y_max"])
            l_info["combined"]["z_min"] = min(l_info["combined"]["z_min"], bbox["z_min"])
            l_info["combined"]["z_max"] = max(l_info["combined"]["z_max"], bbox["z_max"])

        if objs:
            comb = l_info["combined"]
            comb["width"] = round(comb["x_max"] - comb["x_min"], 4)
            comb["length"] = round(comb["y_max"] - comb["y_min"], 4)
            comb["height"] = round(comb["z_max"] - comb["z_min"], 4)
            comb["center_x"] = round((comb["x_min"] + comb["x_max"]) / 2.0, 4)
            comb["center_y"] = round((comb["y_min"] + comb["y_max"]) / 2.0, 4)
            comb["center_z"] = round((comb["z_min"] + comb["z_max"]) / 2.0, 4)

            # Ground baseline test: min Z must be 0.000m +- 0.001m
            z_err = abs(comb["z_min"] - 0.0)
            l_info["ground_baseline_ok"] = z_err <= 0.001
            if not l_info["ground_baseline_ok"]:
                report["summary"]["total_ground_baseline_violations"] += 1

            # Cardinal placement test
            dist_to_target = math.sqrt((comb["center_x"] - target_pos[0])**2 + (comb["center_y"] - target_pos[1])**2)
            l_info["cardinal_ok"] = dist_to_target <= target_tol
            l_info["distance_to_target"] = round(dist_to_target, 4)

            # Triangle budget test
            l_info["tri_budget_ok"] = tri_budget[0] <= comb["triangles"] <= tri_budget[1]

            landmark_bboxes[l_name] = comb

        report["landmarks"][l_name] = l_info
        print(f"  Landmark: {l_name}")
        print(f"    - Meshes: {l_info['mesh_count']}, Vertices: {l_info['combined']['vertices']:,}, Triangles: {l_info['combined']['triangles']:,} (Budget [{tri_budget[0]}-{tri_budget[1]}]: {l_info['tri_budget_ok']})")
        print(f"    - Non-manifold internal edges: {l_info['combined']['internal_non_manifold']}, Degenerate faces: {l_info['combined']['degenerate_faces']}")
        print(f"    - World Bounding Box: X[{comb['x_min']}, {comb['x_max']}], Y[{comb['y_min']}, {comb['y_max']}], Z[{comb['z_min']}, {comb['z_max']}]")
        print(f"    - Ground Baseline: Z_min = {comb['z_min']}m (Err: {abs(comb['z_min']):.4f}m, OK: {l_info['ground_baseline_ok']})")
        print(f"    - Centroid: ({comb['center_x']}, {comb['center_y']}) -> Target {target_pos} (Dist: {l_info['distance_to_target']}m, OK: {l_info['cardinal_ok']})")

    # 3. Inter-Landmark Bounding Box Collisions
    print("\n--- [3/6] INTER-LANDMARK 3D SPATIAL CLEARANCE & COLLISION TEST ---")
    landmark_names = list(landmark_bboxes.keys())
    for i in range(len(landmark_names)):
        for j in range(i + 1, len(landmark_names)):
            name1 = landmark_names[i]
            name2 = landmark_names[j]
            b1 = landmark_bboxes[name1]
            b2 = landmark_bboxes[name2]

            # 3D AABB overlap condition
            overlap_x = (b1["x_min"] < b2["x_max"]) and (b1["x_max"] > b2["x_min"])
            overlap_y = (b1["y_min"] < b2["y_max"]) and (b1["y_max"] > b2["y_min"])
            overlap_z = (b1["z_min"] < b2["z_max"]) and (b1["z_max"] > b2["z_min"])

            collides = overlap_x and overlap_y and overlap_z

            # Compute Euclidean clearance between centers and bounding box min distance
            dx = max(0, max(b1["x_min"] - b2["x_max"], b2["x_min"] - b1["x_max"]))
            dy = max(0, max(b1["y_min"] - b2["y_max"], b2["y_min"] - b1["y_max"]))
            dz = max(0, max(b1["z_min"] - b2["z_max"], b2["z_min"] - b1["z_max"]))
            clearance = math.sqrt(dx*dx + dy*dy + dz*dz)

            pair_res = {
                "pair": f"{name1} <-> {name2}",
                "collides": collides,
                "clearance_meters": round(clearance, 4)
            }
            report["aabb_collisions"].append(pair_res)
            if collides:
                report["summary"]["total_aabb_collisions"] += 1
            
            status_str = "COLLISION FAIL" if collides else "CLEAR PASS"
            print(f"  [{status_str}] {name1} vs {name2}: Clearance = {clearance:.2f}m")

    # 4. Inspect Props_Vegetation
    print("\n--- [4/6] PROPS_VEGETATION MODULAR ASSET STRESS TEST ---")
    veg_col = bpy.data.collections.get("Props_Vegetation")
    if veg_col:
        for obj in veg_col.all_objects:
            if obj.type == 'MESH':
                res = analyze_mesh_object(obj)
                # Check ground baseline
                z_min = res["world_bbox"]["z_min"]
                z_ok = abs(z_min - 0.0) <= 0.001
                res["ground_baseline_ok"] = z_ok
                if not z_ok:
                    report["summary"]["total_ground_baseline_violations"] += 1
                report["props_vegetation"][obj.name] = res
                print(f"  Prop: {obj.name} | Tris: {res['triangles']}, Z_min: {z_min}m (OK: {z_ok}), NonManifold: {res['internal_non_manifold_edges']}, UVs: {res['uv_layers']}, Mats: {res['material_slots']}")

    # 5. Inspect Props_Urban
    print("\n--- [5/6] PROPS_URBAN MODULAR ASSET STRESS TEST ---")
    urb_col = bpy.data.collections.get("Props_Urban")
    if urb_col:
        for obj in urb_col.all_objects:
            if obj.type == 'MESH':
                res = analyze_mesh_object(obj)
                z_min = res["world_bbox"]["z_min"]
                z_ok = abs(z_min - 0.0) <= 0.001
                res["ground_baseline_ok"] = z_ok
                if not z_ok:
                    report["summary"]["total_ground_baseline_violations"] += 1
                report["props_urban"][obj.name] = res
                print(f"  Prop: {obj.name} | Tris: {res['triangles']}, Z_min: {z_min}m (OK: {z_ok}), NonManifold: {res['internal_non_manifold_edges']}, UVs: {res['uv_layers']}, Mats: {res['material_slots']}")

    # 6. Overall Verdict
    print("\n--- [6/6] VERDICT DETERMINATION ---")
    s = report["summary"]
    is_approved = (
        s["total_non_manifold_internal_edges"] == 0 and
        s["total_degenerate_faces"] == 0 and
        s["total_ground_baseline_violations"] == 0 and
        s["total_transform_violations"] == 0 and
        s["total_aabb_collisions"] == 0 and
        s["total_material_unassigned_faces"] == 0
    )

    s["verdict"] = "APPROVE" if is_approved else "REQUEST_CHANGES"
    print(f"Total Objects Tested               : {s['total_objects_tested']}")
    print(f"Total Triangles                    : {s['total_triangles']:,}")
    print(f"Internal Non-Manifold Edges Defects: {s['total_non_manifold_internal_edges']}")
    print(f"Degenerate / Zero-Area Faces       : {s['total_degenerate_faces']}")
    print(f"Loose Vertices / Edges             : {s['total_loose_verts']} verts, {s['total_loose_edges']} edges")
    print(f"Ground Baseline Violations         : {s['total_ground_baseline_violations']}")
    print(f"Transform Violations               : {s['total_transform_violations']}")
    print(f"AABB Collisions                    : {s['total_aabb_collisions']}")
    print(f"Material Unassigned Faces          : {s['total_material_unassigned_faces']}")
    print(f"UV Missing Objects                 : {s['total_uv_missing_objects']}")
    print(f"FINAL CHALLENGER VERDICT           : {s['verdict']}")
    print("=" * 80)

    # Save stress test report json
    out_json = "/Users/pavelnovosad/Desktop/Test/stress_test_m2_results.json"
    with open(out_json, "w") as f:
        json.dump(report, f, indent=2)
    print(f"Saved stress test results JSON to {out_json}")

if __name__ == "__main__":
    run_stress_test()
