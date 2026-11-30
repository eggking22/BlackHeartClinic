import bpy,json
from pathlib import Path
B=Path(__file__).resolve().parents[1]
for spec in json.loads((B/'godot/assets/test_furniture/catalog.json').read_text(encoding='utf8')):
 bpy.ops.wm.open_mainfile(filepath=str(B/'art/blender/test_furniture'/f"{spec['id']}.blend"))
 assert bpy.context.scene.name==spec['id'],spec['id']
 assert spec['id'] in bpy.context.scene.objects,spec['id']
 assert any(o.type=='MESH' for o in bpy.context.scene.objects),spec['id']
 print('SOURCE_OPEN_OK',spec['id'])
