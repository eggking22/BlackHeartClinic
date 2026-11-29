"""Street stage 1 only: modular road, sidewalks, curbs and restrained road wear."""
import bpy,json,math
import numpy as np
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project/Street'
LENGTH=60
HALF=LENGTH//2
for folder in ['Assets/Street','Exports/Street','Textures','Previews','Validation']:(OUT/folder).mkdir(parents=True,exist_ok=True)
N=512
y,x=np.mgrid[0:N,0:N]/(N-1)
rng=np.random.default_rng(1128)
grain=(rng.random((N,N))-.5)*.022
cloud=(np.sin(x*math.tau*3+y*math.tau*2)+np.sin(x*math.tau*7-y*math.tau*3))*.0015
asphalt=np.array([.245,.237,.217])[None,None,:]+(grain+cloud)[:,:,None]
sidewalk=np.array([.49,.465,.40])[None,None,:]+(grain*.6+cloud)[:,:,None]
for i in range(2):
    for j in range(2):sidewalk[(x>=i*.5)&(x<(i+1)*.5)&(y>=j*.5)&(y<(j+1)*.5)]+=(i-j)*.014
grout=(np.minimum(np.mod(x*2,1),1-np.mod(x*2,1))<.008)|(np.minimum(np.mod(y*2,1),1-np.mod(y*2,1))<.008)
sidewalk[grout]*=.64
curb=np.array([.43,.415,.37])[None,None,:]+(grain*.7+cloud*.5)[:,:,None]
for name,pixels in [('Asphalt',asphalt),('Paving',sidewalk),('Curb',curb)]:
    pixels[:,-1]=pixels[:,0];pixels[-1]=pixels[0]
    im=bpy.data.images.new('Street_'+name,width=N,height=N)
    rgba=np.ones((N,N,4),np.float32);rgba[:,:,:3]=pixels
    im.pixels.foreach_set(rgba.ravel());im.filepath_raw=str(OUT/'Textures'/f'{name}.png');im.file_format='PNG';im.save()

materials={};root=None;records=[]
def setup(name):
    global root,materials
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.name=name;sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
    sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=True
    sc.render.resolution_x=1400;sc.render.resolution_y=950;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Preview_World');sc.world.color=(.32,.32,.32)
    sc.view_settings.view_transform='AgX'
    materials={}
    for key,col,tex in [('Asphalt',(.245,.237,.217),'Asphalt'),('Paving',(.49,.465,.40),'Paving'),('Curb',(.43,.415,.37),'Curb'),('Marking',(.57,.48,.29),None),('Repair',(.030,.029,.025),None),('Crack',(.014,.013,.011),None)]:
        mat=bpy.data.materials.new('Street_'+key);mat.use_nodes=True;mat.diffuse_color=(*col,1)
        bs=mat.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=.93
        if tex:
            im=bpy.data.images.load(str(OUT/'Textures'/f'{tex}.png'));im.pack()
            node=mat.node_tree.nodes.new('ShaderNodeTexImage');node.image=im
            mat.node_tree.links.new(node.outputs['Color'],bs.inputs['Base Color'])
        materials[key]=mat
    root=empty(name)
    return root

def empty(name,loc=(0,0,0)):
    ob=bpy.data.objects.new(name,None);bpy.context.scene.collection.objects.link(ob);ob.location=loc
    ob.empty_display_type='PLAIN_AXES';ob.empty_display_size=.2
    return ob

def cube(name,loc,size,key,uv=False):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);ob=bpy.context.object;ob.name=name;ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.parent=root;ob.data.materials.append(materials[key])
    if uv:
        layer=ob.data.uv_layers.active
        for poly in ob.data.polygons:
            for li in poly.loop_indices:
                p=ob.data.vertices[ob.data.loops[li].vertex_index].co+ob.location
                layer.data[li].uv=(p.x/size[0]+.5,p.y/size[1]+.5)
    return ob

def polygon(name,pts,key):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(pts,[],[list(range(len(pts)))]);mesh.update()
    ob=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(ob);ob.parent=root;mesh.materials.append(materials[key])
    return ob

def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
def studio(target,scale,loc):
    sc=bpy.context.scene
    for name,pos,power,col in [('Key',(-4,-4,12),1600,(1,.86,.68)),('Fill',(8,8,9),1000,(.83,.9,1))]:
        data=bpy.data.lights.new(name,'AREA');data.energy=power;data.size=8
        ob=bpy.data.objects.new('Preview_'+name,data);sc.collection.objects.link(ob);ob.location=pos;data.color=col;aim(ob,target)
    data=bpy.data.lights.new('Sun','SUN');data.energy=1.2;data.angle=.15;data.color=(1,.88,.72)
    ob=bpy.data.objects.new('Preview_Sun',data);sc.collection.objects.link(ob);ob.rotation_euler=(.5,-.4,-.3)
    bpy.ops.object.camera_add(location=loc);cam=bpy.context.object;cam.name='Preview_Camera';aim(cam,target);cam.data.type='ORTHO';cam.data.ortho_scale=scale;sc.camera=cam

def save_asset(name,expected,extra):
    bpy.context.view_layer.update();obs=[root]+list(root.children_recursive)
    meshes=[o for o in obs if o.type=='MESH']
    pts=[o.matrix_world@Vector(p) for o in meshes for p in o.bound_box]
    lo=[min(p[i] for p in pts) for i in range(3)];hi=[max(p[i] for p in pts) for i in range(3)]
    if expected:assert all(abs(hi[i]-lo[i]-expected[i])<1e-5 for i in range(3)),(name,lo,hi)
    for ob in meshes:ob.data.calc_loop_triangles()
    rec={'name':name,'dimensions_m':[hi[i]-lo[i] for i in range(3)],'bounds_local':[lo,hi],'mesh_count':len(meshes),'triangles':sum(len(o.data.loop_triangles) for o in meshes),'nodes':[o.name for o in obs],**extra}
    records.append(rec)
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Street'/f'{name}.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
    studio((0,0,0),max(rec['dimensions_m'][0],rec['dimensions_m'][1])*1.5+1,(5,-8,8))
    folder=OUT/'Assets/Street'/name;folder.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/f'{name}.blend'))
    print('STREET_ASSET_OK',name,rec['dimensions_m'])

setup('RoadSegment')
cube('RoadSegment_Surface',(0,0,-.075),(2,6,.15),'Asphalt',True)
save_asset('RoadSegment',[2,6,.15],{'origin':'top center','collision_box':{'center':[0,0,-.075],'size':[2,6,.15]},'grid_span':[2,6]})
setup('SidewalkTile')
cube('SidewalkTile_Paving',(0,0,-.075),(1,1,.15),'Paving',True)
save_asset('SidewalkTile',[1,1,.15],{'origin':'top center','collision_box':{'center':[0,0,-.075],'size':[1,1,.15]},'grid_span':[1,1]})
setup('CurbStone')
curb_ob=cube('CurbStone_Block',(0,0,.08),(1,.15,.16),'Curb',True)
mod=curb_ob.modifiers.new('WornEdges','BEVEL');mod.width=.003;mod.segments=1
bpy.ops.object.modifier_apply(modifier=mod.name)
save_asset('CurbStone',[1,.15,.16],{'origin':'bottom center','collision_box':{'center':[0,0,.08],'size':[1,.15,.16]},'grid_span':[1,.15]})
setup('RoadMarking')
# Four separated portions create restrained worn paint without overlapping road faces.
for i,(a,b) in enumerate([(-.75,-.35),(-.33,.03),(.05,.39),(.41,.75)]):
    cube(f'RoadMarking_Paint_{i}',((a+b)/2,0,.001),(b-a,.08,.002),'Marking')
save_asset('RoadMarking',[1.5,.08,.002],{'origin':'road surface center','collision_box':None})
setup('RoadWear')
polygon('RoadWear_Repair',[(-.7,-.28,.001),(-.49,-.39,.001),(.52,-.32,.001),(.70,-.06,.001),(.50,.30,.001),(-.56,.34,.001)],'Repair')
paths=[[(-.95,.40),(-.7,.53),(-.44,.49),(-.2,.65),(.1,.60)],[(.63,-.45),(.79,-.61),(.95,-.65)], [(-.44,.49),(-.46,.73)]]
for j,path in enumerate(paths):
    for i,(a,b) in enumerate(zip(path,path[1:])):
        delta=Vector((b[0]-a[0],b[1]-a[1]));normal=Vector((-delta.y,delta.x)).normalized()*.004
        pts=[(a[0]-normal.x,a[1]-normal.y,.0015),(b[0]-normal.x,b[1]-normal.y,.0015),(b[0]+normal.x,b[1]+normal.y,.0015),(a[0]+normal.x,a[1]+normal.y,.0015)]
        polygon(f'RoadWear_Crack_{j}_{i}',pts,'Crack')
save_asset('RoadWear',None,{'origin':'road surface','collision_box':None,'purpose':'sparse repair and hairline cracks; not repeated on every road segment'})

# Assembly uses references to reusable mesh data; the street is never joined.
setup('Street_Stage1');bpy.data.objects.remove(root,do_unlink=True)
scene=bpy.context.scene;templates={};instances=[]
for rec in records:
    name=rec['name'];path=OUT/'Assets/Street'/name/f'{name}.blend'
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):dst.objects=[n for n in src.objects if n==name or n.startswith(name+'_')]
    templates[name]=[o for o in dst.objects if o]
def instance(name,loc,angle=0):
    copies={o:o.copy() for o in templates[name]}
    for src,ob in copies.items():
        scene.collection.objects.link(ob)
        if src.parent in copies:ob.parent=copies[src.parent]
    parent=next(o for o in copies.values() if o.parent is None)
    parent.name=f'{name}_{sum(1 for i in instances if i["asset"]==name):03d}'
    parent.location=loc;parent.rotation_euler.z=angle
    instances.append({'asset':name,'node':parent.name,'position_blender':list(loc),'rotation_z':angle})
    return parent
for xx in range(-HALF,HALF,2):instance('RoadSegment',(xx+1,5.15,-.15))
for xx in range(-HALF,HALF):
    for yy in [.65,1.65,8.65,9.65]:instance('SidewalkTile',(xx+.5,yy,0))
    for yy in [2.075,8.225]:instance('CurbStone',(xx+.5,yy,-.15))
for xx in np.arange(-HALF+1.5,HALF,3):instance('RoadMarking',(float(xx),5.15,-.148))
for xx,yy,angle in [(-24,6.8,.22),(-16,3.6,-.19),(-7,3.3,.18),(2.7,7.1,-.21),(8,3.9,.12),(18,6.5,-.3),(26,3.4,.15)]:instance('RoadWear',(xx,yy,-.148))
anchor=empty('Anchor_ClinicEntrance',(1.5,0,0));anchor['existing_asset']='Modular/WallWithDoor + DoorFrame + Door';anchor['clear_opening_m']=[2.2,2.5]
empty('Anchor_NearSidewalkEntry',(1.5,.15,0))
for name,obs in templates.items():
    for ob in obs:bpy.data.objects.remove(ob,do_unlink=True)
collision=[{'name':'NearSidewalk','center':[0,1.15,-.075],'size':[LENGTH,2,.15]}, {'name':'FarSidewalk','center':[0,9.15,-.075],'size':[LENGTH,2,.15]}, {'name':'Road','center':[0,5.15,-.225],'size':[LENGTH,6,.15]}, {'name':'NearCurb','center':[0,2.075,-.07],'size':[LENGTH,.15,.16]}, {'name':'FarCurb','center':[0,8.225,-.07],'size':[LENGTH,.15,.16]}]
manifest={'stage':1,'length_m':LENGTH,'road_width_m':6,'sidewalk_width_m':2,'road_surface_z':-.15,'sidewalk_surface_z':0,'curb_top_z':.01,'north':'Blender +Y / Godot -Z','zones_blender_y':{'near_sidewalk':[.15,2.15],'road':[2.15,8.15],'far_sidewalk':[8.15,10.15]},'clinic_entry_blender':[1.5,0,0],'clinic_interface_reserved_y':[0,.15],'walkable_zone_for_stage5':{'x':[-HALF,HALF],'y':[.15,2.15]},'future_player_barriers':[{'name':'NoRoadEntry','center':[0,2.15,2],'size':[LENGTH,.1,4]},{'name':'WestLimit','center':[-HALF,1.15,2],'size':[.1,2,4]},{'name':'EastLimit','center':[HALF,1.15,2],'size':[.1,2,4]}],'collision_boxes':collision,'assets':records,'instances':instances,'notes':'Base street only. Collision/barrier data is provided for stage 5, not yet connected to player gameplay.'}
(OUT/'Validation/street_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Street_Stage1.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
studio((0,5.15,0),66,(26,-38,36))
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Street_Stage1.blend'))
scene.render.filepath=str(OUT/'Previews/Street_Overview.png');bpy.ops.render.render(write_still=True)
cam=scene.camera;cam.location=(4,-3,3.7);aim(cam,(0,3.5,-.05));cam.data.ortho_scale=9
scene.render.filepath=str(OUT/'Previews/Street_SurfaceDetail.png');bpy.ops.render.render(write_still=True)
print('STREET_STAGE1_OK')
