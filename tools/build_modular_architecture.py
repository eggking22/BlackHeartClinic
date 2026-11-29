"""Stage 1 only: reusable 1 m architecture kit, Blender 4.5, no game mutations."""
import bpy, json, math
import numpy as np
from pathlib import Path
from mathutils import Vector

BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project/Modular'
H,T=4.0,.15
for d in ['Assets/Architecture','Exports/Architecture','Textures','Previews','Validation']:
    (OUT/d).mkdir(parents=True,exist_ok=True)
N=512
y,x=np.mgrid[0:N,0:N]/(N-1)
# Periodic color maps: opposing border pixels are equal, so tiles repeat without seams.
grain=.012*np.sin(2*math.pi*(x*3+y*71))+.008*np.sin(2*math.pi*(x*7+y*23))
floor=np.broadcast_to(np.array([.40,.27,.16]),(N,N,3)).copy()+grain[:,:,None]
row=np.minimum((y*5).astype(int),4)
for k in range(5):floor[row==k]+=(k%3-1)*.018
floor[np.minimum(np.mod(y*5,1),1-np.mod(y*5,1))<.012]*=.64
floor[(np.abs(x-.5)<.003)&((row%2)==0)]*=.72
floor[:,0,:]=floor[:,-1,:]=(floor[:,0,:]+floor[:,-1,:])/2
floor[0,:,:]=floor[-1,:,:]=(floor[0,:,:]+floor[-1,:,:])/2
wall=np.broadcast_to(np.array([.71,.65,.51]),(N,N,3)).copy()
wall+=((np.sin(2*math.pi*(x*3+y*2))+.3*np.sin(2*math.pi*(x*7-y*5)))*.008)[:,:,None]
panel=np.broadcast_to(np.array([.25,.34,.25]),(N,N,3)).copy()
panel+=(np.sin(2*math.pi*x*5)*.008)[:,:,None]
panel[np.minimum(np.mod(x*5,1),1-np.mod(x*5,1))<.018]*=.72
wood=np.broadcast_to(np.array([.35,.225,.125]),(N,N,3)).copy()+grain[:,:,None]
for name,rgb in [('FloorWood',floor),('OldPlaster',wall),('GreenWainscot',panel),('DoorWood',wood)]:
    rgb[:,-1]=rgb[:,0];rgb[-1]=rgb[0]
    assert np.allclose(rgb[:,0],rgb[:,-1]) and np.allclose(rgb[0],rgb[-1])
    im=bpy.data.images.new('Modular_'+name,width=N,height=N)
    pixels=np.ones((N,N,4),np.float32);pixels[:,:,:3]=rgb
    im.pixels.foreach_set(pixels.ravel());im.filepath_raw=str(OUT/'Textures'/f'{name}.png');im.file_format='PNG';im.save()

records=[];root=None;collisions=[];mats={}
def new_scene(name):
    global root,collisions,mats
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.name=name+'_Scene';sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
    sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=True
    sc.render.resolution_x=1200;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Studio');sc.world.color=(.22,.22,.22)
    sc.view_settings.view_transform='AgX'
    mats={}
    for key,color,tex in [('Floor',(.4,.27,.16),'FloorWood'),('Plaster',(.71,.65,.51),'OldPlaster'),('Green',(.25,.34,.25),'GreenWainscot'),('Wood',(.35,.225,.125),'DoorWood'),('Trim',(.14,.085,.045),None),('Brass',(.33,.24,.10),None),('Glass',(.58,.73,.69),None)]:
        m=bpy.data.materials.new('Modular_'+key);m.use_nodes=True;m.diffuse_color=(*color,1)
        bs=m.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=.8
        if tex:
            im=bpy.data.images.load(str(OUT/'Textures'/f'{tex}.png'));im.pack()
            node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=im
            m.node_tree.links.new(node.outputs['Color'],bs.inputs['Base Color'])
        if key=='Brass':bs.inputs['Metallic'].default_value=.6
        if key=='Glass':
            bs.inputs['Alpha'].default_value=.18;bs.inputs['Roughness'].default_value=.25
            m.diffuse_color=(*color,.18);m.surface_render_method='DITHERED';m.use_backface_culling=True
        mats[key]=m
    root=empty(name);root['units']='meters';root['north']='Blender +Y / Godot -Z';root['up']='Blender +Z / Godot +Y'
    collisions=[]
    return root

def empty(name,parent=None,loc=(0,0,0)):
    ob=bpy.data.objects.new(name,None);bpy.context.scene.collection.objects.link(ob);ob.parent=parent;ob.location=loc
    ob.empty_display_type='PLAIN_AXES';ob.empty_display_size=.15
    return ob

def cube(name,loc,dims,key,parent=None,bevel=0,uv=None,collision=False):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object;ob.name=name;ob.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(mats[key]);ob.parent=parent or root
    if uv:
        layer=ob.data.uv_layers.active
        for poly in ob.data.polygons:
            for i in poly.loop_indices:
                p=ob.data.vertices[ob.data.loops[i].vertex_index].co+ob.location
                layer.data[i].uv=(p.x+.5,p.y+.5) if uv=='floor' else (p.x+.5,p.z)
    if bevel:
        mod=ob.modifiers.new('Edge','BEVEL');mod.width=bevel;mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if collision:collisions.append({'node':ob.name,'center_blender':list(loc),'size_blender':list(dims)})
    return ob

def wall_piece(label,x0,x1,z0=0,z1=H):
    width=x1-x0
    for a,b,key in [(z0,min(z1,1.05),'Green'),(max(z0,1.05),z1,'Plaster')]:
        if b>a:cube(label+'_'+key,((x0+x1)/2,T/2,(a+b)/2),(width,T,b-a),key,uv='wall')
    for z,h,suffix in [(.055,.11,'Skirting'),(1.055,.045,'Dado')]:
        if z0<z<z1:cube(label+'_'+suffix,((x0+x1)/2,-.01,z),(width,.02,h),'Trim')
    collisions.append({'node':label,'center_blender':[(x0+x1)/2,T/2,(z0+z1)/2],'size_blender':[width,T,z1-z0]})

def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
def studio(target,scale):
    sc=bpy.context.scene
    for label,loc,power,color in [('Key',(-4,-5,8),950,(1,.84,.65)),('Fill',(4,-1,6),650,(.8,.88,1))]:
        data=bpy.data.lights.new('Preview_'+label,'AREA');data.energy=power;data.shape='DISK';data.size=5;data.color=color
        ob=bpy.data.objects.new(data.name,data);sc.collection.objects.link(ob);ob.location=loc;aim(ob,target)
    bpy.ops.object.camera_add(location=(5,-8,6));cam=bpy.context.object;cam.name='Preview_Camera';aim(cam,target)
    cam.data.type='ORTHO';cam.data.ortho_scale=scale;sc.camera=cam

def save_asset(name,span,expected,extra=None,render=True):
    bpy.context.view_layer.update()
    obs=[root]+list(root.children_recursive)
    meshes=[o for o in obs if o.type=='MESH']
    vertices=[o.matrix_world@Vector(p) for o in meshes for p in o.bound_box]
    lo=Vector([min(p[i] for p in vertices) for i in range(3)])
    hi=Vector([max(p[i] for p in vertices) for i in range(3)])
    assert all(abs((hi-lo)[i]-expected[i])<1e-4 for i in range(3)),(name,hi-lo,expected)
    assert root.location.length==0 and root.parent is None
    assert all(all(abs(s-1)<1e-6 for s in o.scale) for o in meshes)
    for ob in meshes:ob.data.calc_loop_triangles()
    rec={'name':name,'grid_span_m':span,'dimensions_m':list(hi-lo),'bounds_blender':[list(lo),list(hi)],'nodes':[o.name for o in obs],'mesh_count':len(meshes),'triangles':sum(len(o.data.loop_triangles) for o in meshes),'collision_boxes':collisions.copy()}
    rec.update(extra or {});records.append(rec)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Architecture'/f'{name}.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
    studio((0,0,(lo.z+hi.z)/2),max(expected[0]*1.6,expected[2]*1.45,1.8))
    folder=OUT/'Assets/Architecture'/name;folder.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/f'{name}.blend'))
    if render:
        bpy.context.scene.render.filepath=str(OUT/'Previews'/f'{name}.png');bpy.ops.render.render(write_still=True)
    print('MODULE_OK',name,rec['dimensions_m'],rec['triangles'])

new_scene('FloorTile')
cube('FloorTile_Surface',(0,0,-.075),(1,1,.15),'Floor',uv='floor',collision=True)
save_asset('FloorTile',1,[1,1,.15],{'origin':'top surface center; z=0'})

for name,left,right in [('WallSegment',-.5,.5),('WallSegment_StartTrim',-.35,.5),('WallSegment_EndTrim',-.5,.35),('WallSegment_BothTrim',-.35,.35)]:
    new_scene(name);wall_piece(name,left,right)
    save_asset(name,1,[right-left,.17,H],{'edge_sockets':[[-.5,0,0],[.5,0,0]],'outward_normal_blender':[0,1,0],'trim_start_m':left+.5,'trim_end_m':.5-right},render=name=='WallSegment')

new_scene('WallCorner')
cube('WallCorner_Lower',(.075,.075,.525),(.15,.15,1.05),'Green',uv='wall')
cube('WallCorner_Upper',(.075,.075,(H+1.05)/2),(.15,.15,H-1.05),'Plaster',uv='wall')
collisions.append({'node':'WallCorner','center_blender':[.075,.075,H/2],'size_blender':[.15,.15,H]})
save_asset('WallCorner',0,[.15,.15,H],{'origin':'grid vertex; filler occupies +X,+Y quadrant','concave_use':'Trim both incident wall ends by 0.15 m before filling the shared outside quadrant.'})

new_scene('WallWithDoor')
wall_piece('WallWithDoor_Left',-1.5,-1.18)
wall_piece('WallWithDoor_Right',1.18,1.5)
wall_piece('WallWithDoor_Lintel',-1.18,1.18,2.58,H)
empty('WallWithDoor_FrameSocket',root)
empty('WallWithDoor_DoorSocket',root)
root['clear_opening_m']=[2.2,2.5];root['rough_opening_m']=[2.36,2.58]
save_asset('WallWithDoor',3,[3,.17,H],{'clear_opening_m':[2.2,2.5],'rough_opening_m':[2.36,2.58],'edge_sockets':[[-1.5,0,0],[1.5,0,0]],'reserved_edges':3})

new_scene('DoorFrame')
for side in [-1,1]:cube('DoorFrame_'+('Left' if side<0 else 'Right'),(side*1.14,.075,1.25),(.08,.19,2.5),'Wood',collision=True)
cube('DoorFrame_Header',(0,.075,2.54),(2.36,.19,.08),'Wood',collision=True)
save_asset('DoorFrame',3,[2.36,.19,2.58],{'clear_opening_m':[2.2,2.5],'snap':'same origin as WallWithDoor'})

new_scene('Door')
for side in [-1,1]:
    suffix='Left' if side<0 else 'Right'
    hinge=empty('Door_Hinge_'+suffix,root,(side*1.095,.075,.01))
    hinge['open_angle_degrees']=side*100;hinge['axis']='Blender local Z / Godot local Y'
    cx=-side*.54375
    for i,px in enumerate([cx-.49875,cx+.49875]):cube('Door_'+suffix+'_Stile_'+str(i),(px,0,1.24),(.09,.045,2.48),'Wood',hinge,.005)
    for i,z in enumerate([.06,.96,2.42]):cube('Door_'+suffix+'_Rail_'+str(i),(cx,0,z),(.9075,.045,.12),'Wood',hinge,.005)
    cube('Door_'+suffix+'_LowerPanel',(cx,.001,.51),(.9075,.031,.78),'Green',hinge,.004)
    cube('Door_'+suffix+'_Glass',(cx,.002,1.69),(.9075,.008,1.34),'Glass',hinge)
    for face in [-1,1]:
        cube('Door_'+suffix+'_HandlePlate_'+str(face),(cx-side*.37,face*.027,1.04),(.045,.012,.20),'Brass',hinge,.003)
        cube('Door_'+suffix+'_Handle_'+str(face),(cx-side*.34,face*.048,1.06),(.13,.022,.025),'Brass',hinge,.005)
    collisions.append({'node':'Door_LeafCollision_'+suffix,'parent':'Door_Hinge_'+suffix,'center_blender':[cx,0,1.24],'size_blender':[1.0875,.045,2.48]})
save_asset('Door',3,[2.19,.118,2.48],{'hinges':['Door_Hinge_Left','Door_Hinge_Right'],'clearance_m':{'floor':.01,'top':.01,'jamb':.005,'center':.015},'snap':'same origin as WallWithDoor; two independently hinged leaves'})

manifest={'stage':1,'wall_height_m':H,'wall_thickness_m':T,'tile_m':1,'initial_tiles':{'x_min':-3,'x_max':2,'south_row_min':0,'south_row_max':3},'world_limits':{'x_min':-50,'x_max':49,'south_row_min':0,'south_row_max':99},'coordinate_conversion':'Blender (x,y,z) -> Godot (x,z,-y)','fixed_entry_blender':[1.5,0,0],'entry_clear_m':[2.2,2.5],'assets':records}
(OUT/'Validation/architecture_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')

# A small static seam/corner sample, not the stage-2 generated room.
new_scene('Architecture_Kit')
bpy.data.objects.remove(root,do_unlink=True)
def append_asset(name,loc,angle=0):
    path=OUT/'Assets/Architecture'/name/f'{name}.blend'
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):dst.objects=[n for n in src.objects if n==name or n.startswith(name+'_') or (name=='Door' and n.startswith('Door_'))]
    for ob in dst.objects:
        if ob is not None:bpy.context.scene.collection.objects.link(ob)
    roots=[o for o in dst.objects if o and o.parent is None]
    assert len(roots)==1,(name,[o.name for o in roots])
    ob=roots[0];ob.location=loc;ob.rotation_euler.z=angle
    return ob
for xx in range(-3,3):
    for yy in [-1,0]:append_asset('FloorTile',(xx+.5,yy+.5,0))
for xx in [-2.5,-1.5,-.5]:append_asset('WallSegment',(xx,1,0))
for yy in [-.5,.5]:append_asset('WallSegment',(-3,yy,0),math.pi/2)
append_asset('WallCorner',(-3,1,0),math.pi/2)
for name in ['WallWithDoor','DoorFrame','Door']:append_asset(name,(1.5,1,0))
studio((0,0,1.65),10)
bpy.context.scene.camera.location=(8,-12,9);aim(bpy.context.scene.camera,(0,0,1.65))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Architecture_Kit.blend'))
bpy.context.scene.render.filepath=str(OUT/'Previews/Architecture_Kit.png');bpy.ops.render.render(write_still=True)
print('MODULAR_STAGE1_OK')
