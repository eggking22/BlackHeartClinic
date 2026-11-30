import bpy, math
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]
import json
for spec in json.loads((BASE/'godot/assets/test_furniture/catalog.json').read_text(encoding='utf8')):
 bpy.ops.wm.open_mainfile(filepath=str(BASE/'art/blender/test_furniture'/f"{spec['id']}.blend"))
 scene=bpy.data.scenes[spec["id"]];bpy.context.window.scene=scene
 for other in list(bpy.data.scenes):
  if other != scene:bpy.data.scenes.remove(other)
 bpy.ops.object.camera_add(location=(4,-6,4));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,.65))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=max(spec['width'],spec['depth'],1.5)*1.35;scene.camera=cam
 scene.render.engine='BLENDER_WORKBENCH';scene.display.shading.light='STUDIO';scene.display.shading.color_type='MATERIAL';scene.display.shading.show_shadows=True;scene.display.shading.show_cavity=True
 scene.render.film_transparent=True;scene.render.resolution_x=320;scene.render.resolution_y=240;scene.render.resolution_percentage=100
 bpy.ops.wm.save_as_mainfile(filepath=str(BASE/'art/blender/test_furniture'/f"{spec['id']}.blend"))
 scene.render.filepath=str(BASE/'godot/assets/test_furniture'/f"{spec['id']}.png");bpy.ops.render.render(write_still=True)
