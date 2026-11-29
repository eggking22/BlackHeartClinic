import bpy
from pathlib import Path
col=bpy.data.collections['ReferenceStyle_Details']
groups={}
for ob in list(col.objects):
 if ob.type=='MESH':groups.setdefault(ob.parent,[]).append(ob)
for parent,obs in groups.items():
 bpy.ops.object.select_all(action='DESELECT')
 for ob in obs:ob.select_set(True)
 bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join()
 ob=bpy.context.object;ob.name='Style_Details_'+parent.name
 bpy.context.view_layer.update();ob.data.transform(ob.matrix_local.copy())
 ob.location=(0,0,0);ob.rotation_euler=(0,0,0);ob.scale=(1,1,1)
if bpy.data.filepath.endswith('Clinic_Neighborhood_Styled.blend'):
 out=Path(bpy.data.filepath).parent
 bpy.ops.object.select_all(action='DESELECT')
 for ob in bpy.context.scene.objects:
  if ob.type in {'MESH','EMPTY'} and not ob.name.startswith('Collider_'):ob.select_set(True)
 bpy.ops.export_scene.gltf(filepath=str(out/'Exports/Clinic_Neighborhood_Styled.glb'),export_format='GLB',use_selection=True,export_extras=True)
 bpy.ops.wm.save_as_mainfile(filepath=str(out/'Clinic_Neighborhood_Styled.blend'))
print('STYLE_STATIC_BATCHES',len(groups))
