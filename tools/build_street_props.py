"""Street stage 3: independent reusable props, then sparse placement on the 60 m street."""
import bpy,json,math
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1];OUT=BASE/'Clinic_Project/Street'
for d in ['Assets/StreetProps','Exports/StreetProps','Previews','Validation']:(OUT/d).mkdir(parents=True,exist_ok=True)
root=None;mats={};font=None;records=[]
def setup(name):
    global root,mats,font
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.name=name;sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
    sc.render.engine='CYCLES';sc.cycles.samples=24;sc.cycles.use_denoising=True
    sc.render.resolution_x=1100;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Studio');sc.world.color=(.25,.25,.25);sc.view_settings.view_transform='AgX'
    palette={'Wood':(.22,.13,.065),'WoodLight':(.30,.19,.095),'Metal':(.07,.09,.08),'Green':(.14,.23,.17),'Leaf':(.26,.32,.12),'LeafLight':(.35,.39,.16),'LeafDark':(.17,.25,.10),'Bark':(.18,.12,.07),'Concrete':(.38,.36,.30),'Soil':(.09,.065,.035),'Terracotta':(.36,.19,.10),'Paper':(.66,.59,.42),'Ink':(.07,.09,.075),'Rust':(.25,.11,.045),'LampGlass':(.78,.65,.40),'Cardboard':(.40,.29,.15)}
    mats={}
    for key,c in palette.items():
        mat=bpy.data.materials.new('Prop_'+key);mat.use_nodes=True;mat.diffuse_color=(*c,1)
        bs=mat.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Roughness'].default_value=.84
        if key=='LampGlass':bs.inputs['Emission Color'].default_value=(*c,1);bs.inputs['Emission Strength'].default_value=.3
        mats[key]=mat
    font=bpy.data.fonts.load('C:/Windows/Fonts/simhei.ttf')
    root=bpy.data.objects.new(name,None);sc.collection.objects.link(root);root['units']='meters';root['origin']='bottom center';root['front']='Blender -Y'

def box(label,loc,dims,mat='Wood',bevel=0,group='Body'):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);ob=bpy.context.object;ob.name=label;ob.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.parent=root;ob.data.materials.append(mats[mat]);ob['group']=group
    if bevel:
        mod=ob.modifiers.new('SoftEdge','BEVEL');mod.width=bevel;mod.segments=1;bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

def cyl(label,loc,radius,depth,mat='Metal',vertices=10,radius_top=None,group='Body'):
    if radius_top is None:bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=loc)
    else:bpy.ops.mesh.primitive_cone_add(vertices=vertices,radius1=radius,radius2=radius_top,depth=depth,location=loc)
    ob=bpy.context.object;ob.name=label;ob.parent=root;ob.data.materials.append(mats[mat]);ob['group']=group
    return ob

def beam(label,a,b,radius,mat='Metal'):
    a,b=Vector(a),Vector(b);ob=cyl(label,(a+b)/2,radius,(b-a).length,mat,8)
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();bpy.context.view_layer.objects.active=ob;bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    return ob

def foliage(label,loc,radius,mat):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=radius,location=loc)
    ob=bpy.context.object;ob.name=label;ob.parent=root;ob.data.materials.append(mats[mat]);ob['group']='Foliage'
    return ob

def lettering(value,loc,size,max_width=None):
    curve=bpy.data.curves.new('Text','FONT');curve.body=value;curve.font=font;curve.size=size;curve.align_x='CENTER';curve.align_y='CENTER';curve.resolution_u=2
    ob=bpy.data.objects.new('Lettering',curve);bpy.context.scene.collection.objects.link(ob);ob.parent=root;ob.location=loc;ob.rotation_euler.x=math.pi/2;curve.materials.append(mats['Ink'])
    bpy.context.view_layer.update()
    if max_width and ob.dimensions.x>max_width:ob.scale*=max_width/ob.dimensions.x
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob;bpy.ops.object.convert(target='MESH');bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    ob['group']='Lettering'

def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
def studio(target,scale):
    sc=bpy.context.scene
    for name,pos,energy in [('Key',(-4,-5,8),900),('Fill',(4,2,6),600)]:
        data=bpy.data.lights.new(name,'AREA');data.energy=energy;data.size=5
        ob=bpy.data.objects.new('Preview_'+name,data);sc.collection.objects.link(ob);ob.location=pos;aim(ob,target)
    bpy.ops.object.camera_add(location=(5,-8,6));cam=bpy.context.object;cam.name='Preview_Camera';aim(cam,target);cam.data.type='ORTHO';cam.data.ortho_scale=scale;sc.camera=cam

def save(name,collision,render=False):
    for group in ['Body','Foliage','Lettering']:
        obs=[o for o in root.children if o.type=='MESH' and o.get('group')==group]
        if not obs:continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs:o.select_set(True)
        bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();ob=bpy.context.object;ob.name=name+'_'+group
        bpy.context.view_layer.update();matrix=ob.matrix_local.copy()
        for v in ob.data.vertices:v.co=matrix@v.co
        ob.location=(0,0,0);ob.rotation_euler=(0,0,0);ob.scale=(1,1,1)
    meshes=[o for o in root.children if o.type=='MESH'];bpy.context.view_layer.update()
    pts=[o.matrix_world@Vector(v) for o in meshes for v in o.bound_box]
    lo=[min(p[i] for p in pts) for i in range(3)];hi=[max(p[i] for p in pts) for i in range(3)]
    assert abs(lo[2])<.001,(name,lo)
    for ob in meshes:ob.data.calc_loop_triangles()
    rec={'name':name,'dimensions_m':[hi[i]-lo[i] for i in range(3)],'bounds_local':[lo,hi],'nodes':[root.name]+[o.name for o in meshes],'triangles':sum(len(o.data.loop_triangles) for o in meshes),'mesh_count':len(meshes),'collision_boxes':collision}
    assert rec['triangles']<5000,(name,rec['triangles']);records.append(rec)
    bpy.ops.object.select_all(action='DESELECT');root.select_set(True)
    for ob in meshes:ob.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/StreetProps'/f'{name}.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
    studio((0,0,hi[2]/2),max(hi[2]*1.4,rec['dimensions_m'][0]*1.8,1.6))
    folder=OUT/'Assets/StreetProps'/name;folder.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/f'{name}.blend'))
    if render:bpy.context.scene.render.filepath=str(OUT/'Previews'/f'{name}.png');bpy.ops.render.render(write_still=True)
    print('PROP_OK',name,rec['triangles'])

setup('StreetLamp')
cyl('Foot',(0,0,.07),.15,.14,'Concrete',8)
cyl('Stem',(0,0,2.05),.055,3.96,'Metal',10)
cyl('BaseSleeve',(0,0,.38),.085,.55,'Green',10)
beam('LampArm',(0,0,3.96),(0,.53,4.08),.045)
box('LampHood',(0,.57,4.07),(.34,.51,.10),'Metal',.015)
box('LampLens',(0,.57,4.01),(.27,.43,.025),'LampGlass',.005)
for z in [.45,1.15]:cyl('WornBand',(0,0,z),.057,.035,'Rust',10)
save('StreetLamp',[{'center':[0,0,2.0],'size':[.30,.30,4.0]}],True)

setup('TrashBin')
box('BinBody',(0,0,.36),(.38,.38,.72),'Green',.025)
box('Foot',(0,0,.025),(.4,.4,.05),'Metal',.008)
box('BinTop',(0,0,.75),(.42,.42,.08),'Metal',.02)
box('Opening',(0,-.193,.59),(.27,.007,.11),'Metal',.01)
for x in [-.115,-.055,.005,.065,.125]:box('Rib',(x,-.194,.30),(.012,.012,.41),'Metal',.003)
save('TrashBin',[{'center':[0,0,.395],'size':[.42,.42,.79]}])

setup('Bench')
for x in [-.62,.62]:
    for y in [-.20,.20]:box('Leg',(x,y,.225),(.07,.07,.45),'Metal',.006)
    beam('BackUpright',(x,.20,.18),(x,.25,.88),.027)
for y in [-.20,-.065,.07,.205]:box('SeatSlat',(0,y,.455),(1.60,.12,.045),'WoodLight',.007)
for z in [.62,.76,.90]:box('BackSlat',(0,.25,z),(1.60,.045,.115),'Wood',.007)
for x in [-.72,.72]:
    box('ArmSupport',(x,.11,.55),(.04,.04,.24),'Metal',.005)
    box('Armrest',(x,0,.68),(.07,.50,.045),'WoodLight',.008)
save('Bench',[{'center':[0,0,.48],'size':[1.60,.56,.96]}],True)

setup('Plant')
cyl('Pot',(0,0,.19),.17,.38,'Terracotta',10,.24)
cyl('Rim',(0,0,.36),.25,.06,'Terracotta',10)
cyl('Soil',(0,0,.391),.21,.008,'Soil',10)
for i in range(5):
    a=i*math.tau/5;px,py=math.cos(a)*.13,math.sin(a)*.13
    beam('PlantStem',(0,0,.38),(px,py,.74+(i%2)*.12),.012,'Bark')
    foliage('Leaves',(px,py,.71+(i%2)*.13),.19,['Green','Leaf','LeafLight'][i%3])
save('Plant',[{'center':[0,0,.45],'size':[.50,.50,.90]}])

setup('Tree')
box('TreePit',(0,0,.04),(.64,.64,.08),'Concrete',.012)
box('Soil',(0,0,.082),(.52,.52,.008),'Soil')
cyl('Trunk',(0,0,1.48),.12,2.80,'Bark',8,.075)
for i,a in enumerate([0,2.1,4.2]):
    px,py=math.cos(a)*.46,math.sin(a)*.46
    beam('Branch',(0,0,2.10),(px,py,2.92),.045,'Bark')
    foliage('Crown',(px,py,3.05),.65,['Leaf','LeafDark','LeafLight'][i])
foliage('TopCrown',(0,0,3.35),.78,'Leaf')
save('Tree',[{'center':[0,0,.04],'size':[.64,.64,.08]},{'center':[0,0,1.5],'size':[.24,.24,3.0]}],True)

setup('BulletinBoard')
for x in [-.56,.56]:box('Post',(x,0,.93),(.07,.07,1.86),'Metal',.007)
box('Backing',(0,0,1.30),(1.4,.12,.95),'Wood',.012)
box('Panel',(0,-.067,1.30),(1.27,.012,.82),'Green')
box('Header',(0,-.077,1.60),(1.18,.008,.18),'Paper')
lettering('社区公告',(0,-.085,1.61),.12,1.0)
for x,z in [(-.39,1.26),(0,1.24),(.39,1.25)]:
    box('Notice',(x,-.078,z),(.31,.008,.40),'Paper')
    for k in range(5):box('PrintedLine',(x,-.084,z+.11-k*.055),(.22-(k%2)*.045,.002,.012),'Ink')
box('RainCap',(0,0,1.83),(1.5,.26,.07),'Metal',.012)
save('BulletinBoard',[{'center':[0,0,.94],'size':[1.5,.26,1.88]}],True)

setup('UtilityPole')
cyl('PoleBase',(0,0,.10),.17,.20,'Concrete',8)
cyl('ConcretePole',(0,0,2.65),.11,5.10,'Concrete',10,.07)
box('Crossarm',(0,0,5.02),(.085,.95,.08),'Wood')
for y in [-.33,.33]:
    cyl('Insulator',(0,y,5.14),.045,.16,'Paper',8)
box('ServiceBox',(0,-.13,1.7),(.22,.12,.32),'Metal',.008)
save('UtilityPole',[{'center':[0,0,2.6],'size':[.34,.34,5.2]}])

setup('SignBoard')
cyl('Foot',(0,0,.04),.12,.08,'Concrete',8)
cyl('Post',(0,0,1.32),.035,2.60,'Metal',8)
box('RoadSign',(0,0,2.45),(.95,.06,.28),'Green',.01)
box('Face',(0,-.035,2.45),(.87,.006,.21),'Paper')
lettering('和平里',(0,-.040,2.45),.14,.76)
save('SignBoard',[{'center':[0,0,1.3],'size':[.24,.24,2.6]}])

setup('Poster')
box('OldPaper',(0,0,.25),(.34,.006,.5),'Paper')
lettering('讲卫生',(0,-.005,.39),.07,.29)
lettering('爱护环境',(0,-.005,.29),.05,.29)
for k in range(4):box('PrintLine',(0,-.005,.20-k*.038),(.24-(k%2)*.05,.002,.008),'Ink')
for x,z in [(-.13,.47),(.13,.47)]:box('Tape',(x,-.005,z),(.05,.003,.04),'Concrete')
save('Poster',[])

setup('CardboardBoxes')
box('LargeCarton',(-.12,0,.22),(.44,.42,.44),'Cardboard',.008)
box('SmallCarton',(.25,.03,.14),(.28,.30,.28),'WoodLight',.005)
for x,y,z,w,d in [(-.12,0,.44,.44,.42),(.25,.03,.28,.28,.30)]:
    box('PackingTape',(x,y,z+.001),(.045,d-.02,.002),'Paper')
    box('Label',(x,y-d/2-.002,z/2),(w*.45,.003,.09),'Paper')
save('CardboardBoxes',[{'center':[.025,0,.22],'size':[.73,.42,.44]}])

# Load the approved street and add only stage-3 props.
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Street_Stage2.blend'))
scene=bpy.context.scene;templates={};instances=[]
for rec in records:
    name=rec['name'];path=OUT/'Assets/StreetProps'/name/f'{name}.blend'
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):dst.objects=[n for n in src.objects if n==name or n.startswith(name+'_')]
    templates[name]=[o for o in dst.objects if o]
def place(name,x,y,z=0,angle=0):
    mapping={o:o.copy() for o in templates[name]}
    for src,ob in mapping.items():
        scene.collection.objects.link(ob)
        if src.parent in mapping:ob.parent=mapping[src.parent]
    r=next(o for o in mapping.values() if o.parent is None);r.name=f'{name}_{sum(i["asset"]==name for i in instances):02d}';r.location=(x,y,z);r.rotation_euler.z=angle
    instances.append({'asset':name,'node':r.name,'position_blender':[x,y,z],'rotation_z':angle})
for x in [-27,-7,9,23]:place('StreetLamp',x,1.88)
for x in [-20,11,28]:place('StreetLamp',x,8.42,angle=math.pi)
for x in [-22,-12,16,28]:place('Tree',x,1.80)
for x in [-24,-13,13,25]:place('Tree',x,8.50)
for x in [-16,12]:place('Bench',x,1.80)
for x in [-16,20]:place('Bench',x,8.50,angle=math.pi)
for x in [-17.3,13.3]:place('TrashBin',x,1.82)
for x in [-14.7,21.3]:place('TrashBin',x,8.50,angle=math.pi)
for x in [-4.2,5.2]:place('Plant',x,1.82)
for x in [-10.5,9.5]:place('Plant',x,8.50)
place('BulletinBoard',-19,1.86)
for x in [-29,-3,24]:place('UtilityPole',x,1.88)
place('SignBoard',-10,1.88)
place('Poster',-8.79,10.135,1.30)
place('Poster',8.78,10.135,1.15)
place('CardboardBoxes',-6.6,9.85)
for obs in templates.values():
    for ob in obs:bpy.data.objects.remove(ob,do_unlink=True)
# Static cables are kept as their own geometry, not baked into lamp/tree meshes.
root=bpy.data.objects.new('StreetCables',None);scene.collection.objects.link(root)
if bpy.data.materials.get('Prop_Metal'):mats['Metal']=bpy.data.materials['Prop_Metal']
for span,(a,b) in enumerate([(-29,-3),(-3,24)]):
    for line,yy in enumerate([1.55,2.21]):
        pts=[(a+(b-a)*t/12,yy,5.22-.35*math.sin(math.pi*t/12)) for t in range(13)]
        for i in range(12):beam(f'Cable_{span}_{line}_{i}',pts[i],pts[i+1],.006)
# Cable endpoints attach at insulator tops, lowest point remains 4.87 m.
scene_objects=[o for o in scene.objects if o.type in {'MESH','EMPTY'}]
bpy.ops.object.select_all(action='DESELECT')
for ob in scene_objects:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Street_Stage3.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
manifest={'stage':3,'street_length_m':60,'assets':records,'instances':instances,'near_walk_corridor':{'x':[-30,30],'y':[.15,1.45],'clear_width_m':1.30},'entrance_keep_clear':{'x':[-.2,3.2],'y':[0,2.15]},'overhead_cable_min_height_m':4.87,'note':'Model and collision metadata only; Godot player integration remains stage 5. Clinic exterior remains stage 4.'}
(OUT/'Validation/props_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
cam=scene.camera;cam.location=(27,-36,28);aim(cam,(0,6,1));cam.data.type='ORTHO';cam.data.ortho_scale=66
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Street_Stage3.blend'))
scene.render.filepath=str(OUT/'Previews/Street_Props_Overview.png');bpy.ops.render.render(write_still=True)
cam.location=(12,-15,10);aim(cam,(0,6,1.4));cam.data.ortho_scale=25
scene.render.filepath=str(OUT/'Previews/Street_Props_Center.png');bpy.ops.render.render(write_still=True)
cam.location=(-8,-7,6);aim(cam,(-18,1.8,1.3));cam.data.ortho_scale=13
scene.render.filepath=str(OUT/'Previews/Street_Props_Detail.png');bpy.ops.render.render(write_still=True)
print('STREET_STAGE3_OK')
