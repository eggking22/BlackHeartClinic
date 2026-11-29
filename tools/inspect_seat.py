exec(open('tools/inspect_character.py').read().split("print('OBJECTS'")[0])
r=bpy.data.objects['HumanArmature']; r.animation_data.action=bpy.data.actions['Man_Sitting']; bpy.context.scene.frame_set(30)
for b in r.pose.bones:
 if b.constraints: print(b.name,[(c.type,getattr(c,'subtarget','')) for c in b.constraints])
e=bpy.data.objects['BaseHuman'].evaluated_get(bpy.context.evaluated_depsgraph_get())
vs=[e.matrix_world@v.co for v in e.data.vertices]
for y in [.3,.5,.7]:
 s=[v.z for v in vs if v.y>y and .6<v.z<1.6]
 print('BUTT',y,min(s) if s else None)
print('feet',[(b.name,tuple(b.location),tuple(b.head)) for b in r.pose.bones if 'Foot' in b.name])
