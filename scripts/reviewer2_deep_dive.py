import bpy
import bmesh
import mathutils
import math

print("=== COLLECTIONS IN BLENDER ===")
for col in bpy.data.collections:
    mesh_objs = [o.name for o in col.objects if o.type == 'MESH']
    all_objs = [o.name for o in col.all_objects if o.type == 'MESH']
    print(f"Collection: '{col.name}' (objects: {len(mesh_objs)}, all_objects: {len(all_objs)})")
    if len(mesh_objs) > 0:
        print(f"   direct mesh objects: {mesh_objs[:10]} ...")

print("\n=== MASTER SCENE ROOT OBJECTS ===")
for o in bpy.data.objects:
    if o.parent is None:
        print(f"Root object: {o.name} (type: {o.type}, collection count: {len(o.users_collection)})")

print("\n=== NON-MANIFOLD EDGES AUDIT ===")
for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.edges.ensure_lookup_table()
    bad_edges = []
    for e in bm.edges:
        if len(e.link_faces) > 2:
            bad_edges.append((e.index, "more_than_2_faces", len(e.link_faces)))
        elif len(e.link_faces) == 0:
            bad_edges.append((e.index, "wire_edge_0_faces", 0))
    bm.free()
    if bad_edges:
        print(f"Mesh '{obj.name}' has {len(bad_edges)} non-manifold/wire edges: {bad_edges[:5]}")

print("\n=== UNAPPLIED ROTATION AUDIT ===")
rot_count = 0
for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    rx, ry, rz = obj.rotation_euler.x, obj.rotation_euler.y, obj.rotation_euler.z
    if abs(rx) > 1e-4 or abs(ry) > 1e-4 or abs(rz) > 1e-4:
        rot_count += 1
        print(f"Mesh '{obj.name}' rotation_euler: ({rx:.4f}, {ry:.4f}, {rz:.4f})")
print(f"Total mesh objects with non-zero rotation: {rot_count}")

print("\n=== GROUNDING AUDIT PER MESH OBJECT (Z min/max) ===")
# Group by landmark name prefix or collection
for obj in bpy.data.objects:
    if obj.type != 'MESH':
        continue
    corners = [obj.matrix_world @ mathutils.Vector(c) for c in obj.bound_box]
    z_min = min(c.z for c in corners)
    z_max = max(c.z for c in corners)
    # Print only landmark baseline / main objects
    if any(k in obj.name for k in ["Ground", "Track", "Shell", "Colonnade", "Slabs", "Canopy", "Stairs", "Pond", "Pitch"]):
        print(f"Mesh '{obj.name:30s}': Z in [{z_min:+.4f}m, {z_max:+.4f}m]")
