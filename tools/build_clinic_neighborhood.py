"""Integration milestone 2: sightline enclosure around the approved clinic/street.
No gameplay mutations. Southern background is explicitly replaceable on expansion.
"""
import bpy, json, math, random, hashlib
from pathlib import Path
from mathutils import Vector

BASE=Path(__file__).resolve().parents[1]
PROJECT=BASE/'Clinic_Project'
SOURCE=PROJECT/'Integration/Clinic_Street_Integrated.blend'
OUT=PROJECT/'Neighborhood'
for d in ['Assets','Exports','Previews','Validation']:(OUT/d).mkdir(parents=True,exist_ok=True)
source_hash=hashlib.sha256(SOURCE.read_bytes()).hexdigest()
bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
sc=bpy.context.scene;sc.name='Clinic_Neighborhood'
sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
original_objects={o.name:list(sum((list(row) for row in o.matrix_world),[])) for o in sc.objects if o.type in {'EMPTY','MESH'}}
cols={}
for name in ['Background_North','Background_ReplaceOnExpansion','Background_Corners','Background_Distant','Street_VisualExtensions','Environment_Ground','Environment_SkyDetails']:
    col=bpy.data.collections.new(name);sc.collection.children.link(col);cols[name]=col
records=[];instances=[];templates={};root=None;collisions=[]
font=bpy.data.fonts.load('C:/Windows/Fonts/simhei.ttf')
random.seed(1129)

def material(key,c,rough=.88):
    mat=bpy.data.materials.new('Neighborhood_'+key);mat.use_nodes=True;mat.diffuse_color=(*c,1)
    bs=mat.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=rough
    return mat
mats={key:material(key,c) for key,c in {
    'Ochre':(.52,.43,.30),'Sage':(.29,.36,.29),'WarmGray':(.46,.45,.39),
    'Plaster':(.64,.59,.46),'Brick':(.37,.24,.17),'BrickLight':(.46,.31,.22),
    'Green':(.16,.24,.19),'Wood':(.21,.14,.08),'Metal':(.17,.19,.17),
    'Roof':(.23,.24,.21),'RoofTile':(.30,.23,.19),'Window':(.14,.23,.24),
    'WindowLight':(.27,.34,.31),'Ink':(.10,.13,.105),'Paper':(.69,.62,.46),
    'Rust':(.28,.15,.09),'Earth':(.30,.31,.25),'Cloud':(.76,.79,.76)}.items()}
for key in ['Asphalt','Paving','Curb','Marking']:
    mats[key]=next(m for m in bpy.data.materials if m.name.split('.')[0]=='Street_'+key)

def begin(name,col='Background_North'):
    global root,collisions
    root=bpy.data.objects.new(name,None);cols[col].objects.link(root)
    root['origin']='front bottom center';root['front']='local -Y';root['units']='meters'
    root['non_enterable']=True;root['background_only']=True;collisions=[]
    return root

def attach(ob,name,key,group):
    ob.name=root.name+'_'+name
    for col in list(ob.users_collection):col.objects.unlink(ob)
    root.users_collection[0].objects.link(ob);ob.parent=root
    ob.data.materials.append(mats[key]);ob['group']=group
    return ob

def box(name,p,size,key,group='Details',collision=False,uv=False):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p);ob=bpy.context.object;ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    attach(ob,name,key,group)
    if uv:
        for poly in ob.data.polygons:
            for li in poly.loop_indices:
                v=ob.data.vertices[ob.data.loops[li].vertex_index].co+ob.location
                ob.data.uv_layers.active.data[li].uv=(v.x,v.y)
    if collision:collisions.append({'center':list(p),'size':list(size)})
    return ob

def beam(name,a,b,radius,key='Metal',group='Details'):
    a,b=Vector(a),Vector(b)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8,radius=radius,depth=(b-a).length,location=(a+b)/2)
    ob=bpy.context.object;ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    return attach(ob,name,key,group)

def text(value,p,size,key='Ink'):
    curve=bpy.data.curves.new('FacadeText','FONT');curve.body=value;curve.font=font
    curve.size=size;curve.align_x='CENTER';curve.align_y='CENTER';curve.resolution_u=1
    ob=bpy.data.objects.new(root.name+'_Lettering',curve);root.users_collection[0].objects.link(ob)
    ob.parent=root;ob.location=p;ob.rotation_euler.x=math.pi/2;curve.materials.append(mats[key])
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
    bpy.ops.object.convert(target='MESH');bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    ob['group']='Lettering'

def window(x,z,w=1.15,h=1.30):
    box('WindowRecess',(x,-.013,z),(w+.12,.022,h+.12),'Wood')
    box('DarkGlazing',(x,-.027,z),(w,.016,h),'Window')
    # Opaque windows imply closed background buildings, no full interior scene.
    box('Reflection',(x+w*.24,-.038,z+h*.12),(w*.37,.003,h*.66),'WindowLight')
    for px in [x-w/2,x,x+w/2]:box('WindowVertical',(px,-.05,z),(.038,.07,h+.06),'Wood')
    for zz in [z-h/2,z+h/2]:box('WindowHorizontal',(x,-.05,zz),(w+.08,.07,.045),'Wood')
    box('Sill',(x,-.06,z-h/2-.06),(w+.18,.12,.075),'Plaster')

def closed_door(x,width=1.0,height=2.3,color='Green'):
    box('DoorFrame',(x,-.012,height/2),(width+.12,.025,height+.08),'Wood')
    box('ClosedDoor',(x,-.033,height/2),(width,.025,height),color)
    for z in [.52,1.34]:box('DoorPanel',(x,-.05,z),(width-.14,.012,.58),'Wood')
    box('DoorHandle',(x+width*.34,-.07,1.0),(.035,.04,.15),'Metal')

def weather(height):
    for i in range(5):
        x=-2.6+i*1.17;z=.20+(i%3)*.19;w=.11+(i%2)*.12
        points=[(x-w,-.006,z),(x-w*.4,-.006,z+.07),(x+w*.7,-.006,z+.05),(x+w,-.006,z-.03),(x,-.006,z-.08)]
        mesh=bpy.data.meshes.new('PlasterChip');mesh.from_pydata(points,[],[[0,1,2,3,4]])
        ob=bpy.data.objects.new('PlasterChip',mesh);attach(ob,'PlasterChip','Plaster','Details')
    beam('Drainpipe',(2.78,-.085,.08),(2.78,-.085,height-.12),.025)
    for z in [.4,1.6,2.8]:box('PipeBracket',(2.78,-.085,z),(.08,.05,.025),'Rust')

def hip_roof(height,rise=.35):
    # Solid gable roof, two broad low-poly slopes and closed ends.
    v=[(-3.08,-.16,height),(3.08,-.16,height),(-3.08,5.16,height),(3.08,5.16,height),(-3.08,2.5,height+rise),(3.08,2.5,height+rise)]
    faces=[(0,1,5,4),(4,5,3,2),(0,4,2),(1,3,5),(0,2,3,1)]
    mesh=bpy.data.meshes.new('RoofMesh');mesh.from_pydata(v,[],faces);mesh.update()
    attach(bpy.data.objects.new('Roof',mesh),'GableRoof','RoofTile','Roof')
    box('Ridge',(0,2.5,height+rise+.02),(6.20,.12,.06),'Roof','Roof')

def shell(height,paint):
    box('ClosedMass',(0,2.5,height/2),(6,5,height),paint,'Shell',True)
    box('Plinth',(0,-.015,.16),(6,.03,.32),'Brick','Shell')
    box('Cornice',(0,0,height-.10),(6.10,.22,.14),'Plaster','Shell')

def export(path,obs):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)

def save_asset():
    # Consolidate only rigid parts within this asset; repeated instances share meshes.
    for group in sorted({ob.get('group') for ob in root.children if ob.type=='MESH'}):
        obs=[ob for ob in root.children if ob.type=='MESH' and ob.get('group')==group]
        bpy.ops.object.select_all(action='DESELECT')
        for ob in obs:ob.select_set(True)
        bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();ob=bpy.context.object;ob.name=root.name+'_'+group
        bpy.context.view_layer.update();matrix=ob.matrix_local.copy()
        ob.data.transform(matrix);ob.location=(0,0,0);ob.rotation_euler=(0,0,0);ob.scale=(1,1,1)
    obs=[root]+list(root.children_recursive);meshes=[ob for ob in obs if ob.type=='MESH']
    bpy.context.view_layer.update()
    points=[ob.matrix_world@Vector(v) for ob in meshes for v in ob.bound_box]
    lo=[min(p[k] for p in points) for k in range(3)];hi=[max(p[k] for p in points) for k in range(3)]
    for ob in meshes:ob.data.calc_loop_triangles()
    rec={'name':root.name,'bounds_local':[lo,hi],'dimensions_m':[hi[k]-lo[k] for k in range(3)],
         'triangles':sum(len(ob.data.loop_triangles) for ob in meshes),'nodes':[ob.name for ob in obs],'collision_boxes':list(collisions)}
    root['collision_boxes_json']=json.dumps(collisions)
    records.append(rec);templates[root.name]=obs
    folder=OUT/'Assets'/root.name;folder.mkdir(exist_ok=True)
    asset_scene=bpy.data.scenes.new(root.name+'_Asset');asset_scene.unit_settings.system='METRIC';asset_scene.unit_settings.scale_length=1
    for ob in obs:asset_scene.collection.objects.link(ob)
    bpy.data.libraries.write(str(folder/(root.name+'.blend')),{asset_scene},path_remap='ABSOLUTE',fake_user=True)
    bpy.data.scenes.remove(asset_scene)
    export(OUT/'Exports'/(root.name+'.glb'),obs)
    print('NEIGHBORHOOD_ASSET',root.name,rec['triangles'],flush=True)

begin('OchreRowHouse');shell(4.15,'Ochre');hip_roof(4.15,.42)
closed_door(-1.8)
for x in [-.1,1.55]:window(x,2.05,1.12,1.35)
for x in [-1.8,-.1,1.55]:box('Transom',(x,-.025,3.39),(.72,.045,.34),'Green')
box('NumberPlaque',(-2.47,-.07,2.40),(.25,.045,.24),'Green');weather(4.15);save_asset()

begin('ShutterWorkshop');shell(3.65,'Sage')
box('FlatRoof',(0,2.5,3.70),(6.15,5.2,.10),'Roof','Roof')
box('ShutterFrame',(-.92,-.02,1.22),(2.88,.05,2.44),'Wood')
box('Shutter',(-.92,-.052,1.20),(2.70,.025,2.40),'Metal')
for i in range(17):box('ShutterRib',(-.92,-.07,.10+i*.137),(2.70,.016,.018),'WarmGray')
window(1.68,1.91,1.15,1.05)
box('WorkshopSign',(-.4,-.055,2.99),(4.45,.07,.46),'Paper')
text('修鞋 · 配钥匙',(-.40,-.094,2.99),.29)
weather(3.65);save_asset()

begin('SageResidence');shell(4.50,'WarmGray');hip_roof(4.50,.31)
closed_door(1.90,1.0,2.35,'Green')
for x in [-1.8,-.10]:
    window(x,2.12,1.20,1.52)
    for xx in [x-.4,x,x+.4]:box('WindowGrille',(xx,-.10,2.12),(.018,.018,1.42),'Metal')
box('Band',(0,-.018,3.42),(6,.036,.09),'Plaster')
for x in [-1.8,-.1,1.9]:box('UpperVent',(x,-.027,3.89),(.60,.035,.25),'Green')
weather(4.50);save_asset()

begin('BrickCourtyard');shell(3.25,'Brick')
box('Coping',(0,2.5,3.30),(6.12,5.15,.10),'Roof','Roof')
closed_door(0,1.7,2.45,'Green')
for x in [-2.0,2.0]:
    box('VentRecess',(x,-.018,2.15),(.85,.025,.58),'Metal')
    for xx in [-.28,0,.28]:box('VentBars',(x+xx,-.046,2.15),(.065,.04,.58),'Plaster')
for row in range(3):
    for j in range(9):
        x=-2.7+j*.63+(row%2)*.16
        if abs(x)>1.0:box('ExposedBrick',(x,-.009,.30+row*.16),(.52,.015,.11),'BrickLight')
weather(3.25);save_asset()

begin('DistantRoofHouse');shell(4.30,'Plaster');hip_roof(4.30,.43)
for x in [-1.9,0,1.9]:
    box('DistantWindow',(x,-.025,2.25),(1.05,.035,1.25),'Window','Shell')
    box('DistantSill',(x,-.04,1.59),(1.15,.07,.06),'Wood','Shell')
closed_door(0,.9,1.4,'Green');save_asset()

begin('GroundSurround','Environment_Ground')
root['origin']='world origin, top at -0.16 m';root['non_enterable']=False
box('Base',(0,-20,-.24),(220,200,.16),'Earth','Ground',True)
save_asset()

# One reusable eastern corner surface kit, mirrored by 180 degrees about main road centre for west.
begin('StreetTurnExtension','Street_VisualExtensions')
root['origin']='main street east end (x=30, y=5.15), road top z=-0.15'
box('RoadStraight',(4.5,0,-.225),(9,6,.15),'Asphalt','Road',True,True)
box('RoadNorth',(6,10,-.225),(6,14,.15),'Asphalt','Road',True,True)
box('NearPavement',(5.5,-4,-.075),(11,2,.15),'Paving','Pavement',True,True)
box('FarPavement',(1.5,4,-.075),(3,2,.15),'Paving','Pavement',True,True)
box('OutsidePavement',(10,9,-.075),(2,24,.15),'Paving','Pavement',True,True)
box('InsidePavement',(2,14,-.075),(2,8,.15),'Paving','Pavement',True,True)
box('EndPavement',(6,18,-.075),(6,2,.15),'Paving','Pavement',True,True)
for x in range(9):box('NearCurb',(x+.5,-3.075,-.07),(1,.15,.16),'Curb','Curb',True,True)
for x in range(3):box('FarCurb',(x+.5,3.075,-.07),(1,.15,.16),'Curb','Curb',True,True)
for y in range(20):box('OutsideCurb',(9.075,-2.5+y,-.07),(.15,1,.16),'Curb','Curb',True,True)
for y in range(7):box('InsideCurb',(2.925,10.5+y,-.07),(.15,1,.16),'Curb','Curb',True,True)
for x in range(6):box('EndCurb',(3.5+x,16.925,-.07),(1,.15,.16),'Curb','Curb',True,True)
for x in [1,4]:box('Dash',(x,0,-.149),(1.5,.08,.002),'Marking','Marking')
for y in [7,10,13]:box('Dash',(6,y,-.149),(.08,1.5,.002),'Marking','Marking')
save_asset()

def place(name,p,angle=0,col='Background_North',replace=False,label=None):
    mapping={o:o.copy() for o in templates[name]}
    for src,ob in mapping.items():
        cols[col].objects.link(ob)
        if src.parent in mapping:ob.parent=mapping[src.parent]
    r=next(o for o in mapping.values() if o.parent is None)
    r.name=label or f'{name}_Instance_{sum(i["asset"]==name for i in instances):02d}'
    r.location=p;r.rotation_euler=(0,0,angle)
    r['replace_on_expansion']=replace
    rec={'asset':name,'node':r.name,'position_blender':list(p),'rotation_z':angle,'collection':col,'replace_on_expansion':replace}
    if replace:
        co,si=math.cos(angle),math.sin(angle)
        points=[(p[0]+x*co-y*si,p[1]+x*si+y*co) for x in [-3,3] for y in [0,5]]
        rec['occupied_plot_bounds_blender']=[min(v[0] for v in points),max(v[0] for v in points),min(v[1] for v in points),max(v[1] for v in points)]
        r['occupied_plot_bounds_blender']=rec['occupied_plot_bounds_blender']
        r['expansion_policy']='Remove/replace this entire background root when a purchased tile intersects its plot; never register it as permanent clinic architecture.'
    instances.append(rec)
    return r

styles=['OchreRowHouse','ShutterWorkshop','SageResidence','BrickCourtyard']
for side in [-1,1]:
    for i,x in enumerate([12,18,24,30]):place(styles[(i+(side==1))%4],(side*x,10.15,0))
    for i,x in enumerate([6.15,12.15,18.15,24.15,30.15,36.15]):
        place(styles[(i+2*(side==1))%4],(side*x,-.02,0),math.pi,'Background_ReplaceOnExpansion',True)
    for i,y in enumerate([1.15,7.15,13.15,19.15]):
        place(styles[(i+1)%4],(side*41,y,0),-side*math.pi/2,'Background_ReplaceOnExpansion' if i==0 else 'Background_Corners',i==0)
    for i,x in enumerate([33,39]):place(styles[(i+2)%4],(side*x,24.15,0),0,'Background_Corners')
for x in [-24,-12,0,12,24]:place('DistantRoofHouse',(x,20.15,0),col='Background_Distant')
for x in [-27,-15,-3,9,21,33]:place('DistantRoofHouse',(x,-12,0),math.pi,'Background_ReplaceOnExpansion',True)
place('GroundSurround',(0,0,0),col='Environment_Ground')
place('StreetTurnExtension',(30,5.15,0),col='Street_VisualExtensions',label='East_StreetTurn')
# Reflect vertices and local collider X for western twin, with applied transforms and outward normals.
west_obs=[]
for src in templates['StreetTurnExtension']:
    ob=src.copy()
    if ob.type=='MESH':
        ob.data=src.data.copy()
        for v in ob.data.vertices:v.co.x=-v.co.x
        for polygon in ob.data.polygons:polygon.flip()
    west_obs.append(ob)
mapping=dict(zip(templates['StreetTurnExtension'],west_obs))
for src,ob in mapping.items():
    if src.parent in mapping:ob.parent=mapping[src.parent]
templates['StreetTurnWest']=west_obs
west=place('StreetTurnWest',(-30,5.15,0),col='Street_VisualExtensions',label='West_StreetTurn')
west['collision_boxes_json']=json.dumps([{'center':[-c['center'][0],c['center'][1],c['center'][2]],'size':c['size']} for c in next(r for r in records if r['name']=='StreetTurnExtension')['collision_boxes']])

# Fill the small setback between neighbouring frontages and the original sidewalk, flush with pavement.
begin('FrontageAprons','Environment_Ground');root['non_enterable']=False
for side in [-1,1]:box('Apron',(side*21.15,.065,-.075),(36,.17,.15),'Paving','Ground',True,True)
save_asset();place('FrontageAprons',(0,0,0),col='Environment_Ground')

# Reuse approved trees for distant roof silhouettes; none are inserted into the near walkway.
tree_source=next(o for o in sc.objects if o.type=='EMPTY' and o.name.startswith('Tree_'))
templates['ExistingTree']=[tree_source]+list(tree_source.children_recursive)
for x,y in [(-31,18),(-18,17),(-6,18),(6,17),(18,18),(29,18),(-34,-9),(-21,-9),(-9,-8),(3,-9),(15,-9),(27,-9)]:
    r=place('ExistingTree',(x,y,0),col='Background_Distant' if y>0 else 'Background_ReplaceOnExpansion',replace=y<0)
    if y<0:r['occupied_plot_bounds_blender']=[x-1,x+1,y-1,y+1];instances[-1]['occupied_plot_bounds_blender']=list(r['occupied_plot_bounds_blender'])
del templates['ExistingTree'] # The original street tree must never be deleted as a construction template.

begin('SkyCloudCluster','Environment_SkyDetails');root['origin']='cloud cluster centre';root['non_enterable']=False
for i,(x,z,s) in enumerate([(-3,0,2.3),(0,.7,2.7),(3,.1,2.1)]):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=1,location=(x,0,z));ob=bpy.context.object;ob.scale=(s,s*.5,s*.42)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);attach(ob,'Cloud','Cloud','Cloud')
save_asset()
for p in [(-35,60,18),(10,68,22),(55,45,24),(-65,-30,20),(35,-70,26)]:place('SkyCloudCluster',p,col='Environment_SkyDetails')

for obs in templates.values():
    for ob in obs:
        if ob.name in bpy.data.objects:bpy.data.objects.remove(ob,do_unlink=True)

# A portable sky specification accompanies GLB; Blender's world shader itself is not a glTF feature.
sky={'sky_top_color':[.24,.40,.58],'sky_horizon_color':[.64,.69,.68],'ground_bottom_color':[.30,.31,.25],
     'ground_horizon_color':[.64,.69,.68],'sky_curve':.2,'energy_multiplier':.65,
     'godot_target':'WorldEnvironment + ProceduralSkyMaterial in milestone 3; not embedded in GLB'}
(OUT/'Exports/sky_environment.json').write_text(json.dumps(sky,indent=2),encoding='utf8')
world=bpy.data.worlds.new('Neighborhood_DaylightSky');world.use_nodes=True;sc.world=world
nt=world.node_tree;nt.nodes.clear()
tex=nt.nodes.new('ShaderNodeTexCoord');sep=nt.nodes.new('ShaderNodeSeparateXYZ')
ramp=nt.nodes.new('ShaderNodeValToRGB');ramp.color_ramp.elements[0].position=0;ramp.color_ramp.elements[0].color=(.64,.69,.68,1)
ramp.color_ramp.elements[1].position=.85;ramp.color_ramp.elements[1].color=(.24,.40,.58,1)
bg=nt.nodes.new('ShaderNodeBackground');bg.inputs['Strength'].default_value=.65
out=nt.nodes.new('ShaderNodeOutputWorld')
nt.links.new(tex.outputs['Normal'],sep.inputs[0]);nt.links.new(sep.outputs['Z'],ramp.inputs[0]);nt.links.new(ramp.outputs[0],bg.inputs['Color']);nt.links.new(bg.outputs[0],out.inputs[0])

# Source architecture/furniture stays identical; only background and preview world have been added.
bpy.context.view_layer.update()
for name,mat in original_objects.items():
    assert name in bpy.data.objects,name
    now=list(sum((list(row) for row in bpy.data.objects[name].matrix_world),[]))
    assert max(abs(a-b) for a,b in zip(now,mat))<1e-5,name
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest()==source_hash
new_visuals=[o for col in cols.values() for o in col.objects if o.type in {'MESH','EMPTY'}]
all_visuals=[o for o in sc.objects if o.type in {'MESH','EMPTY'} and not o.name.startswith('Collider_')]
export(OUT/'Exports/Neighborhood_Background.glb',new_visuals)
export(OUT/'Exports/Clinic_Neighborhood.glb',all_visuals)
triangle_count=0
for ob in all_visuals:
    if ob.type=='MESH':ob.data.calc_loop_triangles();triangle_count+=len(ob.data.loop_triangles)
manifest={'milestone':2,'source':str(SOURCE),'source_sha256':source_hash,'street_playable_length_m':60,
          'near_sidewalk_bounds_blender':{'x':[-30,30],'y':[.15,1.45]},'entry_blender':[1.5,0,0],
          'original_object_transforms':original_objects,'assets':records,'instances':instances,
          'scene_triangles':triangle_count,'background_mesh_count':sum(o.type=='MESH' for o in new_visuals),
          'sky':sky,'expansion_note':'Replace-on-expansion metadata is prepared; actual replacement logic is not implemented in this modeling stage.',
          'pending':'Godot player movement, road limits, endpoint boundaries and lighting verification in milestone 3.'}
(OUT/'Validation/neighborhood_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=True
sc.render.resolution_x=1440;sc.render.resolution_y=900;sc.render.resolution_percentage=100
cam=sc.camera;cam.data.clip_end=300;cam.data.type='PERSP';cam.data.lens=32
def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
cam.location=(12,17,9);aim(cam,(0,0,1.7))
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.clip_end=300;area.spaces.active.region_3d.view_location=(0,3,1.8)
            area.spaces.active.region_3d.view_distance=27;area.spaces.active.region_3d.view_rotation=cam.rotation_euler.to_quaternion()
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Clinic_Neighborhood.blend'))

def render(name,p,target,lens=25):
    cam.data.type='PERSP';cam.data.lens=lens;cam.location=p;aim(cam,target)
    sc.render.filepath=str(OUT/'Previews'/name);bpy.ops.render.render(write_still=True)
render('Clinic_With_Neighbors.png',(8,9,3.4),(-.5,-.2,2),27)
render('Sidewalk_Look_East.png',(1.5,.85,1.65),(24,4.0,1.8),24)
render('Sidewalk_Look_West.png',(1.5,.85,1.65),(-24,4.0,1.8),24)
render('East_Street_End.png',(29,.85,1.65),(39,6,2),24)
render('West_Street_End.png',(-29,.85,1.65),(-39,6,2),24)
for ob in bpy.data.objects['Clinic_Door'].children:
    if 'Hinge_Left' in ob.name:ob.rotation_euler.z=math.radians(-100)
    if 'Hinge_Right' in ob.name:ob.rotation_euler.z=math.radians(100)
render('Clinic_Door_View.png',(1.5,-1.8,1.65),(1.5,12,1.9),25)
cam.data.type='ORTHO';cam.data.ortho_scale=95;cam.location=(48,-62,60);aim(cam,(0,6,0))
sc.render.filepath=str(OUT/'Previews/Neighborhood_Overview.png');bpy.ops.render.render(write_still=True)

# Make compact independent .blend files open onto their asset scene rather than an empty startup scene.
for rec in records:
    name=rec['name'];path=OUT/'Assets'/name/(name+'.blend')
    bpy.ops.wm.open_mainfile(filepath=str(path))
    asset_scene=next(s for s in bpy.data.scenes if name in s.objects);bpy.context.window.scene=asset_scene
    for other in list(bpy.data.scenes):
        if other!=asset_scene:bpy.data.scenes.remove(other)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                region=area.spaces.active.region_3d
                region.view_location=Vector([(rec['bounds_local'][0][i]+rec['bounds_local'][1][i])/2 for i in range(3)])
                region.view_distance=max(3,max(rec['dimensions_m'])*1.5)
                region.view_rotation=Vector((0,6,-3)).to_track_quat('-Z','Y')
                area.spaces.active.clip_end=400
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
print('NEIGHBORHOOD_MILESTONE2_OK',triangle_count,flush=True)
