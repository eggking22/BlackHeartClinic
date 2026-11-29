import bpy,os,json
from mathutils import Vector
root='E:/BlackHeartClinic'
bpy.ops.wm.open_mainfile(filepath=root+'/Clinic_Project/character-model/Blends-20261128T182549Z-1-001/Blends/Male_Casual.blend')
rig=bpy.data.objects['HumanArmature']; mesh=bpy.data.objects['BaseHuman']
for track in list(rig.animation_data.nla_tracks): rig.animation_data.nla_tracks.remove(track)
rig.animation_data.action=None
for a in list(bpy.data.actions):
 if a.name not in ['Man_Idle','Man_Walk','Man_Sitting','Man_Standing']: bpy.data.actions.remove(a); continue
 for fc in list(a.fcurves):
  if 'pose.bones[' in fc.data_path:
   name=fc.data_path.split('"')[1]
   if name not in rig.pose.bones: a.fcurves.remove(fc)
# Chair-specific derivatives preserve the author's pose, with feet planted via IK.
for suffix, height in [('Doctor',.51),('Patient',.47)]:
 original=bpy.data.actions['Man_Sitting']
 rig.animation_data.action=original
 bpy.context.scene.frame_set(30)
 hip=rig.pose.bones['Hips'].head.copy()
 lift=height+.07-hip.z*.375
 adjustments={}
 for name in ['Foot.L','Foot.R']:
  bone=rig.pose.bones[name]
  old=bone.location.copy()
  mat=bone.matrix.copy(); mat.translation.z-=lift/.375
  bone.matrix=mat
  adjustments[name]=bone.location-old
 rig.animation_data.action=None
 action=original.copy(); action.name='Man_Seated'+suffix
 for name,delta in adjustments.items():
  path='pose.bones["'+name+'"].location'
  for axis in range(3):
   fc=action.fcurves.find(path,index=axis)
   if fc:
    for key in fc.keyframe_points:
     key.co.y+=delta[axis]; key.handle_left.y+=delta[axis]; key.handle_right.y+=delta[axis]
   else:
    fc=action.fcurves.new(path,index=axis)
    fc.keyframe_points.insert(0,delta[axis]); fc.keyframe_points.insert(200,delta[axis])

mesh.data.validate()
rig.animation_data.action=bpy.data.actions['Man_Idle']; bpy.context.scene.frame_set(0)
for im in bpy.data.images:
 if im.source=='FILE':
  try: im.pack()
  except: pass
bpy.context.scene.unit_settings.system='METRIC'
os.makedirs(root+'/godot/assets/characters',exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=root+'/Clinic_Project/Characters/Quaternius/Pedestrian.blend')
bpy.ops.export_scene.gltf(filepath=root+'/godot/assets/characters/Male_Casual.glb',export_format='GLB',export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True)
