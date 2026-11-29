"""Give compact Blender-library assets a real startup scene and usable viewport."""
import bpy, json
from pathlib import Path
from mathutils import Vector
OUT=Path(__file__).resolve().parents[1]/'Clinic_Project/Integration'
manifest=json.loads((OUT/'Validation/integration_manifest.json').read_text())
for rec in manifest['assets']:
    name=rec['name'];path=OUT/'Assets'/name/(name+'.blend')
    bpy.ops.wm.open_mainfile(filepath=str(path))
    scene=next(s for s in bpy.data.scenes if name in s.objects)
    bpy.context.window.scene=scene
    for other in list(bpy.data.scenes):
        if other!=scene:bpy.data.scenes.remove(other)
    root=scene.objects[name]
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                region=area.spaces.active.region_3d
                region.view_location=Vector([(rec['bounds_local'][0][k]+rec['bounds_local'][1][k])/2 for k in range(3)])
                region.view_distance=max(2,max(rec['dimensions_m'])*1.6)
                region.view_rotation=Vector((0,-6,-3)).to_track_quat('-Z','Y')
                area.spaces.active.clip_end=200
    bpy.ops.object.select_all(action='DESELECT')
    root.select_set(True);bpy.context.view_layer.objects.active=root
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    assert root.name in bpy.context.scene.objects
    print('NATIVE_STARTUP_SCENE_OK',name,flush=True)
