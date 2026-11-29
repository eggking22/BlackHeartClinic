"""Run with bundled Blender. Regenerates the editable prototype and GLB."""
import bpy
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)

def material(name, color):
    m = bpy.data.materials.new(name)
    m.diffuse_color = (*color, 1)
    m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (*color, 1)
    m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.8
    return m

teal = material('Clinic teal', (0.12, 0.38, 0.38))
cream = material('Warm plaster', (0.80, 0.83, 0.71))
wood = material('Oak', (0.45, 0.27, 0.13))
white = material('Porcelain', (0.88, 0.93, 0.86))
metal = material('Dark metal', (0.07, 0.13, 0.14))
red = material('Medical coral', (0.72, 0.19, 0.13))
glass = material('Window blue', (0.36, 0.66, 0.75))
leaf = material('Plant', (0.18, 0.39, 0.18))

def cube(name, pos, scale, mat, bevel=0.035):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new('Soft edges', 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj

cube('Floor', (0, 0, -0.12), (8, 6, 0.24), cream)
cube('Back wall', (0, 3, 1.6), (8, 0.18, 3.4), cream)
cube('Left wall', (-4, 0, 1.6), (0.18, 6, 3.4), cream)
cube('Back wainscot', (0, 2.88, 0.6), (8, 0.08, 1.3), teal)
cube('Left wainscot', (-3.88, 0, 0.6), (0.08, 6, 1.3), teal)
for x in range(-4, 5):
    cube('Floor grout', (x, 0, 0.006), (0.012, 6, 0.008), teal, 0)
for y in range(-3, 4):
    cube('Floor grout', (0, y, 0.007), (8, 0.012, 0.008), teal, 0)
cube('Desk surface', (0, -0.8, 0.88), (2.8, 1.15, 0.16), wood)
cube('Desk front', (0, -1.26, 0.44), (2.6, 0.12, 0.8), teal)
for x in [-1.2, 1.2]:
    for y in [-1.2, -0.4]: cube('Desk leg', (x, y, 0.42), (0.12, 0.12, 0.84), metal)
cube('Computer', (-0.8, -0.5, 1.25), (0.7, 0.13, 0.5), metal)
cube('Screen', (-0.8, -0.58, 1.25), (0.61, 0.02, 0.4), glass)
cube('Prescription pad', (0.6, -0.9, 0.99), (0.5, 0.36, 0.02), white)
for y in [0.5, -2]:
    cube('Chair seat', (0, y, 0.48), (0.7, 0.65, 0.12), teal)
    cube('Chair back', (0, y + 0.3, 0.9), (0.7, 0.12, 0.8), teal)
    for x in [-0.26, 0.26]:
        for dy in [-0.23, 0.23]: cube('Chair leg', (x, y + dy, 0.23), (0.07, 0.07, 0.46), metal)
cube('Pharmacy cabinet', (2.5, 2.5, 1.0), (2.0, 0.55, 2), white)
for z in [0.65, 1.25, 1.85]:
    cube('Shelf', (2.5, 2.16, z), (1.9, 0.12, 0.08), wood)
    for i in range(6):
        cube('Medicine carton', (1.75 + i * 0.3, 2.16, z + 0.2), (0.18, 0.23, 0.3), teal if i % 2 else red)
cube('Window', (-2.5, 2.87, 2.05), (1.7, 0.09, 1.3), glass)
for x in [-3.35, -2.5, -1.65]: cube('Window frame', (x, 2.8, 2.05), (0.07, 0.07, 1.4), white)
cube('Cross vertical', (0, 2.78, 2.2), (0.16, 0.1, 0.7), red)
cube('Cross horizontal', (0, 2.77, 2.2), (0.65, 0.1, 0.16), red)
cube('Plant pot', (-3, -2, 0.3), (0.55, 0.55, 0.6), wood)
for dx, dy, z in [(0,0,1.1),(.2,0,.9),(-.2,.1,.85)]:
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.4, location=(-3+dx,-2+dy,z))
    bpy.context.object.data.materials.append(leaf)
bpy.context.scene.render.engine = 'BLENDER_EEVEE'
bpy.context.preferences.filepaths.temporary_directory = str(ROOT / 'runtime/temp')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT / 'art/blender/clinic.blend'))
bpy.ops.export_scene.gltf(filepath=str(ROOT / 'godot/assets/clinic.glb'), export_format='GLB', export_yup=True)
print('CLINIC_ASSETS_OK')
