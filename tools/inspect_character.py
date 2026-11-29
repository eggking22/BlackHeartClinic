import bpy,json
p='E:/BlackHeartClinic/Clinic_Project/character-model/Blends-20261128T182549Z-1-001/Blends/Male_Casual.blend'
bpy.ops.wm.open_mainfile(filepath=p)
print('OBJECTS',[(o.name,o.type,tuple(o.dimensions)) for o in bpy.data.objects])
print('ACTIONS',[(a.name,tuple(a.frame_range)) for a in bpy.data.actions])
for o in bpy.data.objects:
 if o.type=='ARMATURE': print('BONES',[(b.name,tuple(b.head_local)) for b in o.data.bones])
