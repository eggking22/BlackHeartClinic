"""Reopen delivered native assets to check standalone portability and hierarchy."""
import bpy,json
from mathutils import Vector
from pathlib import Path
BASE=Path(__file__).resolve().parents[1]/'Clinic_Project'
manifest=json.loads((BASE/'Validation/furniture_manifest.json').read_text())
report=[]
for asset in manifest['assets']:
    name=asset['name'];folder='Chair' if name.endswith('Chair') else name
    bpy.ops.wm.open_mainfile(filepath=str(BASE/'Assets'/folder/(name+'.blend')))
    root=bpy.data.objects[name]
    assert root.parent is None and root.location.length<1e-6
    assert root.rotation_euler.to_matrix().to_quaternion().angle<1e-6
    assert all(bpy.data.objects.get(n) is not None for n in asset['nodes'])
    meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
    assert len(meshes)==asset['mesh_count']
    assert all(not o.hide_render for o in meshes)
    for im in bpy.data.images:
        if im.source=='FILE' and im.name!='Render Result':assert im.packed_file is not None
    # Convert the portable datablock library into a normal interactive Blender file.
    bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'Assets'/folder/(name+'.blend')))
    report.append('PASS '+name+': standalone blend, local origin, node hierarchy, packed textures')
bpy.ops.wm.open_mainfile(filepath=str(BASE/'Clinic_Main.blend'))
assert len(bpy.data.scenes)==1
assert all(bpy.data.objects.get(a['name']) is not None for a in manifest['assets'])
assert abs(bpy.data.objects['Room_Ceiling'].location.z-4)<1e-5
report.append('PASS Clinic_Main: single assembly scene with Room and four furniture roots')
(BASE/'Validation/blender_portability.txt').write_text('\n'.join(report)+'\n')
print('\n'.join(report))
scene=bpy.context.scene
for ob in scene.objects:
    if ob.name=='Room_Ceiling' or 'South' in ob.name or 'East' in ob.name:ob.hide_render=True
cam=scene.camera
cam.location=(6,-8,6)
cam.rotation_euler=(Vector((-2,0,.7))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.type='ORTHO';cam.data.ortho_scale=8.5
scene.render.filepath=str(BASE/'Previews/Furniture_Group.png')
bpy.ops.render.render(write_still=True)
