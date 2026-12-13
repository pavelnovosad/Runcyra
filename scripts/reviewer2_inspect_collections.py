import bpy

print("ALL COLLECTIONS:")
for c in bpy.data.collections:
    print(f"Collection: '{c.name}'")
    for o in c.objects:
        print(f"   -> {o.name} ({o.type})")

print("\nSCENE COLLECTION HIERARCHY:")
def print_col_tree(col, indent=0):
    print("  " * indent + f"📁 {col.name}")
    for o in col.objects:
        print("  " * (indent + 1) + f"📄 {o.name} ({o.type})")
    for child in col.children:
        print_col_tree(child, indent + 1)

print_col_tree(bpy.context.scene.collection)
