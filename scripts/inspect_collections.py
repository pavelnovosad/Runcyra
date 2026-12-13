import bpy

print("=" * 80)
print("SCENE COLLECTIONS AND OBJECTS")
print("=" * 80)

def print_collection(col, indent=""):
    print(f"{indent}Collection: '{col.name}' (Direct objects: {len(col.objects)}, All objects: {len(col.all_objects)})")
    for o in col.objects:
        print(f"{indent}  - {o.name} [{o.type}] at {tuple(round(v,1) for v in o.location)}")
    for child in col.children:
        print_collection(child, indent + "    ")

for root_col in bpy.context.scene.collection.children:
    print_collection(root_col)

print("\nDirect in Master Scene Collection:")
for o in bpy.context.scene.collection.objects:
    print(f"  - {o.name} [{o.type}]")

print("=" * 80)
