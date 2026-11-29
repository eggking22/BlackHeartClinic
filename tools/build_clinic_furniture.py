"""Modular furniture, Blender 4.5. Rebuilds only the authorized four assets and assembly."""
import bpy, json, math
import numpy as np
from pathlib import Path
from mathutils import Vector

BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project'
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Assets/Room/Room.blend'))
scene=bpy.context.scene
scene.cycles.samples=40
scene.render.resolution_x=1400
scene.render.resolution_y=1050
scene.render.resolution_percentage=100
room_objects=list(scene.objects)
room_root=bpy.data.objects['Room']
cam=scene.camera
for ob in room_objects:
    if ob.type=='MESH': ob.hide_render=True
    ob.hide_set(False)
scene.world.color=(.25,.25,.25)

def material(name,color,rough=.75,metal=0):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes=True; m.diffuse_color=(*color,1)
    bs=m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    return m

wood=material('Furniture_AgedWalnut',(.28,.15,.07))
# One portable wood-grain map shared by all furniture; no procedural shader dependency.
N=512
yy,xx=np.mgrid[0:N,0:N]/N
rng=np.random.default_rng(28)
grain=np.sin(yy*900+np.sin(xx*9)*2)*.012+np.sin(yy*163+xx*12)*.009
rgb=np.array([.36,.235,.135])[None,None,:]+grain[:,:,None]+(rng.random((N,N,1))-.5)*.012
rgba=np.ones((N,N,4),np.float32);rgba[:,:,:3]=rgb
im=bpy.data.images.new('Furniture_WalnutGrain',width=N,height=N)
im.pixels.foreach_set(rgba.ravel());im.filepath_raw=str(OUT/'Textures/Furniture_WalnutGrain.png');im.file_format='PNG';im.save();im.pack()
t=wood.node_tree.nodes.new('ShaderNodeTexImage');t.image=im
wood.node_tree.links.new(t.outputs['Color'],wood.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
dark=material('Furniture_DarkEndgrain',(.115,.065,.03))
green=material('Furniture_FadedGreen',(.105,.19,.14),.88)
metal=material('Furniture_DarkMetal',(.055,.065,.06),.6,.55)
brass=material('Furniture_DullBrass',(.32,.23,.105),.5,.65)
glass=material('Furniture_Glass',(.63,.78,.72),.22)
glass.diffuse_color=(.63,.78,.72,.16)
bs=glass.node_tree.nodes['Principled BSDF'];bs.inputs['Alpha'].default_value=.16
glass.surface_render_method='DITHERED'
glass.use_backface_culling=True
assets=[];records=[];active_root=None

def empty(name,parent=None,loc=(0,0,0)):
    ob=bpy.data.objects.new(name,None);scene.collection.objects.link(ob)
    ob.parent=parent;ob.location=loc;ob.empty_display_type='PLAIN_AXES';ob.empty_display_size=.12
    return ob

def start(name):
    global active_root
    active_root=empty(name)
    active_root['units']='meters';active_root['front']='Blender -Y / Godot +Z'
    return active_root

def cube(name,pos,size,mat=wood,parent=None,bevel=.008):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos)
    ob=bpy.context.object;ob.name=name;ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(mat)
    if bevel:
        mod=ob.modifiers.new('LowPolyEdge','BEVEL');mod.width=bevel;mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
        mod=ob.modifiers.new('FaceNormals','WEIGHTED_NORMAL');mod.keep_sharp=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    ob.parent=parent or active_root
    return ob

def cylinder(name,pos,radius,depth,mat=metal,parent=None,axis=None,vertices=10):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=pos)
    ob=bpy.context.object;ob.name=name;ob.data.materials.append(mat)
    if axis:
        ob.rotation_euler=Vector(axis).to_track_quat('Z','Y').to_euler()
        bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    ob.parent=parent or active_root
    return ob

def beam(name,a,b,width,depth,mat=wood,parent=None):
    a,b=Vector(a),Vector(b)
    ob=cube(name,(a+b)/2,(width,depth,(b-a).length),mat,parent)
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    bpy.context.view_layer.objects.active=ob
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    return ob

def merge(name,objects,parent):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.join();ob=bpy.context.object;ob.name=name
    # Preserve geometry while resetting each rigid-part origin to its parent pivot.
    bpy.context.view_layer.update()
    matrix=ob.matrix_local.copy()
    for v in ob.data.vertices:v.co=matrix@v.co
    ob.location=(0,0,0);ob.rotation_euler=(0,0,0);ob.scale=(1,1,1)
    return ob

def descendants(root):return [root]+list(root.children_recursive)
def rigid_children(root):return [o for o in root.children if o.type=='MESH']
def aim(ob,p):ob.rotation_euler=(Vector(p)-ob.location).to_track_quat('-Z','Y').to_euler()
def bounds(root):
    bpy.context.view_layer.update()
    vs=[o.matrix_world@Vector(v) for o in root.children_recursive if o.type=='MESH' for v in o.bound_box]
    lo=Vector([min(v[i] for v in vs) for i in range(3)])
    hi=Vector([max(v[i] for v in vs) for i in range(3)])
    return lo,hi

def finish(root,folder,expected=None,colliders=None):
    name=root.name
    obs=descendants(root); meshes=[o for o in obs if o.type=='MESH']
    lo,hi=bounds(root);dims=hi-lo
    assert abs(lo.z)<.001,(name,lo)
    if expected:assert all(abs(dims[i]-expected[i])<.002 for i in range(3)),(name,dims,expected)
    assert all(all(abs(s-1)<1e-6 for s in o.scale) for o in meshes)
    assert len({o.name for o in obs})==len(obs)
    tris=0
    for ob in meshes:ob.data.calc_loop_triangles();tris+=len(ob.data.loop_triangles)
    assert tris<6000,(name,tris)
    record={'name':name,'dimensions_blender_m':list(dims),'triangles':tris,'mesh_count':len(meshes),'nodes':[o.name for o in obs],'collision_local_blender':colliders or []}
    records.append(record);assets.append(root)
    path=OUT/'Assets'/folder;path.mkdir(parents=True,exist_ok=True)
    # Each asset blend is a standalone datablock library with its own scene and camera.
    asset_scene=bpy.data.scenes.new(name+'_Scene')
    asset_scene.unit_settings.system='METRIC';asset_scene.unit_settings.scale_length=1
    asset_scene.world=scene.world
    for ob in obs:asset_scene.collection.objects.link(ob)
    for ob in room_objects:
        if ob.type in {'LIGHT','CAMERA'}:asset_scene.collection.objects.link(ob)
    cam.location=(dims.x*1.8,-max(dims.x,dims.y)*2.4,dims.z*1.5+.3);aim(cam,(0,0,dims.z*.5))
    cam.data.type='ORTHO';cam.data.ortho_scale=max(dims.x*2.0,dims.z*1.8,1.5)
    asset_scene.camera=cam
    bpy.data.libraries.write(str(path/f'{name}.blend'),{asset_scene},fake_user=True)
    bpy.data.scenes.remove(asset_scene)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports'/f'{name}.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
    for other in assets:
        for ob in descendants(other):ob.hide_render=other!=root
    scene.render.filepath=str(OUT/'Previews'/f'{name}.png');bpy.ops.render.render(write_still=True)
    for ob in obs:ob.hide_render=True
    print('ASSET_SAVED',json.dumps(record))

# 1. Medicine cabinet: dimensions include feet, crown and handles.
cab=start('MedicineCabinet')
for x in [-.51,.51]:
    for y in [-.125,.125]:cube('MedicineCabinet_Foot',(x,y,.065),(.11,.10,.13),dark)
cube('MedicineCabinet_Plinth',(0,0,.15),(1.2,.4,.10))
cube('MedicineCabinet_Crown',(0,0,1.76),(1.2,.4,.08))
for x in [-.565,.565]:cube('MedicineCabinet_Side',(x,0,.96),(.07,.37,1.52))
cube('MedicineCabinet_Back',(0,.17,.96),(1.06,.035,1.52),dark)
cube('MedicineCabinet_Bottom',(0,0,.235),(1.08,.34,.07))
merge('MedicineCabinet_Body',rigid_children(cab),cab)
for i,z in enumerate([.60,1.00,1.40],1):
    cube(f'MedicineCabinet_Shelf_{i}',(0,0,z),(1.06,.32,.035))
    slot=empty(f'MedicineCabinet_Storage_{i}',cab,(0,-.02,z+.02));slot['purpose']='future_medicine_storage';slot['usable_width_m']=1.03
for side in [-1,1]:
    suffix='Left' if side<0 else 'Right'
    hinge=empty('MedicineCabinet_Hinge_'+suffix,cab,(side*.525,-.16,.25))
    hinge['axis']='local Z';hinge['open_angle_degrees']=side*100
    cx=-side*.2575
    for px in [cx-.2275,cx+.2275]:cube('Cabinet_DoorStile',(px,0,.735),(.06,.045,1.47),wood,hinge)
    for z in [.035,1.435]:cube('Cabinet_DoorRail',(cx,0,z),(.455,.045,.07),wood,hinge)
    cube('Cabinet_DoorLowerPanel',(cx,.002,.16),(.45,.026,.20),wood,hinge)
    cube('Cabinet_DoorDivider',(cx,0,.285),(.455,.045,.05),wood,hinge)
    cylinder('Cabinet_Handle',(cx-side*.16,-.031,.72),.018,.016,brass,hinge,(0,1,0))
    merge('MedicineCabinet_DoorFrame_'+suffix,rigid_children(hinge),hinge)
    cube('MedicineCabinet_Glass_'+suffix,(cx,.004,.86),(.447,.006,1.08),glass,hinge,0)
finish(cab,'MedicineCabinet',[1.2,.4,1.8],[{'name':'Body','center':[0,0,.9],'size':[1.2,.4,1.8]}])

# 2. Desk, two pedestals with independently sliding hollow drawer trays.
desk=start('DoctorDesk')
cube('Desk_Top',(0,0,.7135),(1.6,.8,.067),wood,bevel=.012)
cube('Desk_TopInset',(0,0,.7485),(.98,.57,.003),green,bevel=0)
for side in [-1,1]:
    x=side*.59
    cube('Desk_Plinth',(x,.025,.045),(.38,.65,.09),dark)
    for dx in [-.175,.175]:cube('Desk_PedestalSide',(x+dx,.02,.38),(.03,.66,.60))
    cube('Desk_PedestalBack',(x,.335,.38),(.32,.025,.60),dark)
cube('Desk_ModestyPanel',(0,.30,.47),(.8,.035,.38))
merge('DoctorDesk_Body',rigid_children(desk),desk)
for side in [-1,1]:
    for i,z in enumerate([.19,.385,.58],1):
        suffix=('Left' if side<0 else 'Right')+f'_{i}'
        drawer=empty('DoctorDesk_Drawer_'+suffix,desk,(side*.59,-.035,z))
        drawer['slide_axis']='local -Y';drawer['travel_m']=.28
        cube('Drawer_Front',(0,-.315,0),(.335,.045,.175),wood,drawer)
        cube('Drawer_FrontInset',(0,-.339,0),(.265,.005,.11),dark,drawer,.004)
        cube('Drawer_Bottom',(0,-.01,-.07),(.30,.55,.018),wood,drawer,.002)
        for x in [-.145,.145]:cube('Drawer_Side',(x,-.01,-.015),(.02,.55,.11),wood,drawer,.002)
        cube('Drawer_Back',(0,.255,-.015),(.28,.02,.11),wood,drawer,.002)
        for x in [-.055,.055]:cube('Drawer_HandleMount',(x,-.345,0),(.016,.02,.02),brass,drawer,.003)
        cube('Drawer_Handle',(0,-.353,0),(.13,.014,.018),brass,drawer,.004)
        merge('DoctorDesk_DrawerMesh_'+suffix,rigid_children(drawer),drawer)
empty('DoctorDesk_WorkSurface',desk,(0,0,.75))['purpose']='future_items_surface'
finish(desk,'DoctorDesk',[1.6,.8,.75],[{'name':'Top','center':[0,0,.715],'size':[1.6,.8,.07]},{'name':'LeftPedestal','center':[-.59,0,.34],'size':[.38,.7,.68]},{'name':'RightPedestal','center':[.59,0,.34],'size':[.38,.7,.68]},{'name':'Modesty','center':[0,.30,.47],'size':[.8,.035,.38]}])

# 3. Doctor chair: fixed five-spoke base, independent swivel group and seating markers.
doctor=start('DoctorChair')
cylinder('Chair_GasLift',(0,0,.265),.045,.37)
cylinder('Chair_GasSleeve',(0,0,.18),.065,.20)
for i in range(5):
    a=i*math.tau/5
    px,py=math.cos(a)*.30,math.sin(a)*.30
    beam('Chair_Spoke',(0,0,.14),(px,py,.075),.055,.045,metal)
    cylinder('Chair_Caster',(px,py,.045),.045,.055,metal,axis=(-math.sin(a),math.cos(a),0),vertices=8)
merge('DoctorChair_Base',rigid_children(doctor),doctor)
swivel=empty('DoctorChair_Swivel',doctor,(0,0,.43));swivel['axis']='local Z';swivel['rotation_degrees']=360
cube('DoctorChair_SeatShell',(0,0,0),(.51,.49,.06),dark,swivel,.014)
cube('DoctorChair_Cushion',(0,-.005,.04),(.49,.47,.07),green,swivel,.025)
for x in [-.19,.19]:beam('DoctorChair_BackSupport',(x,.19,.0),(x,.23,.44),.035,.035,metal,swivel)
cube('DoctorChair_BackShell',(0,.235,.43),(.48,.065,.36),dark,swivel,.02)
cube('DoctorChair_BackCushion',(0,.194,.43),(.445,.035,.315),green,swivel,.015)
for x in [-.285,.285]:
    beam('DoctorChair_ArmSupport',(x,.11,.015),(x,.11,.23),.025,.025,metal,swivel)
    cube('DoctorChair_Armrest',(x,-.025,.25),(.06,.36,.045),dark,swivel,.01)
merge('DoctorChair_Upper',rigid_children(swivel),swivel)
empty('DoctorChair_SeatAnchor',swivel,(0,-.025,.08))['purpose']='seated_character_hips'
empty('DoctorChair_ExitAnchor',doctor,(.85,0,0))['purpose']='standing_exit_feet'
finish(doctor,'Chair',colliders=[{'name':'SeatEnvelope','center':[0,0,.55],'size':[.70,.70,1.10]}])

# 4. Fixed wooden patient chair.
patient=start('PatientChair')
for x in [-.205,.205]:
    for y in [-.195,.195]:
        cube('PatientChair_Leg',(x,y,.215),(.055,.055,.43),wood,bevel=.005)
cube('PatientChair_Seat',(0,0,.445),(.48,.46,.05),wood,bevel=.012)
for x in [-.205,.205]:
    cube('PatientChair_BackPost',(x,.195,.66),(.055,.055,.50),wood,bevel=.006)
    cube('PatientChair_SideStretcher',(x,0,.18),(.035,.39,.035),dark,bevel=.003)
cube('PatientChair_FrontStretcher',(0,-.195,.18),(.41,.035,.035),dark,bevel=.003)
cube('PatientChair_BackTop',(0,.195,.88),(.46,.065,.06),wood,bevel=.01)
for x in [-.12,0,.12]:cube('PatientChair_BackSlat',(x,.20,.70),(.075,.035,.30),wood,bevel=.004)
merge('PatientChair_Body',rigid_children(patient),patient)
empty('PatientChair_SeatAnchor',patient,(0,-.02,.47))['purpose']='seated_character_hips'
finish(patient,'Chair',colliders=[{'name':'ChairEnvelope','center':[0,0,.455],'size':[.48,.46,.91]}])

# Assembly: existing room plus exactly four requested furniture assets.
layout={'MedicineCabinet':((-4.75,.65,0),math.pi/2),'DoctorDesk':((-.3,-.5,0),0),'DoctorChair':((-.3,-1.4,0),math.pi),'PatientChair':((-.3,.40,0),0)}
for root in assets:
    pos,rot=layout[root.name];root.location=pos;root.rotation_euler.z=rot
    for ob in descendants(root):ob.hide_render=False
for ob in room_objects:
    if ob.type=='MESH':ob.hide_render=False
for rec in records:
    pos,angle=layout[rec['name']]
    rec['placement_blender']={'position':list(pos),'rotation_z':angle}
    root=bpy.data.objects[rec['name']]
    lo,hi=bounds(root);rec['world_bounds_blender']=[list(lo),list(hi)]
    rec['collision_world_godot']=[]
    for c in rec['collision_local_blender']:
        p=root.matrix_world@Vector(c['center']);s=c['size']
        # All assembled rotations are quarter turns; these boxes remain axis-aligned.
        sx,sy=(s[1],s[0]) if abs(math.sin(angle))>.9 else (s[0],s[1])
        rec['collision_world_godot'].append({'name':rec['name']+'_'+c['name'],'center':[p.x,p.z,-p.y],'size':[sx,s[2],sy]})
rear=records[2]['world_bounds_blender'][0][1]+4-.024
aisle=5-.024-records[1]['world_bounds_blender'][1][0]
assert rear>=1.0 and aisle>=1.2
manifest={'room_m':[10,8,4],'door_opening_m':[2.2,2.5],'assets':records,'doctor_rear_clearance_m':rear,'east_main_aisle_m':aisle,'cabinet_interaction_zone_blender':{'center':[-3.9,.65,0],'size':[1.2,1.4,1.8]},'note':'Seat and exit anchors are model metadata, not gameplay animation.'}
(OUT/'Validation/furniture_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
bpy.ops.object.select_all(action='DESELECT')
for ob in descendants(room_root):ob.select_set(True)
for root in assets:
    for ob in descendants(root):ob.select_set(True)
bpy.context.view_layer.objects.active=desk
bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Clinic_Main.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
# Keep packed images portable in the main assembly too.
cam.location=(10,-14,13);aim(cam,(0,0,1.5));cam.data.type='ORTHO';cam.data.ortho_scale=17.5
bpy.data.objects['Room_Ceiling'].hide_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Clinic_Main.blend'))
bpy.data.objects['Room_Ceiling'].hide_render=True
for ob in room_objects:
    if 'South' in ob.name or 'East' in ob.name:ob.hide_render=True
scene.render.filepath=str(OUT/'Previews/Clinic_Assembled.png');bpy.ops.render.render(write_still=True)
cam.location=(4,-5,4);aim(cam,(-.6,-.4,.5));cam.data.ortho_scale=5.6
scene.render.filepath=str(OUT/'Previews/Furniture_Closeup.png');bpy.ops.render.render(write_still=True)
print('FURNITURE_ASSEMBLY_OK',json.dumps(manifest))
