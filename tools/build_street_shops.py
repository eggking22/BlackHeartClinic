"""Stage 2: three distinct closed background storefronts, no enterable interiors."""
import bpy,json,math,struct
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project/Street'
for path in ['Assets/Shops','Exports/Shops','Previews','Validation']:(OUT/path).mkdir(parents=True,exist_ok=True)
root=None;mats={};font=None;records=[]

def setup(name):
    global root,mats,font
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.name=name;sc.unit_settings.system='METRIC';sc.unit_settings.scale_length=1
    sc.render.engine='CYCLES';sc.cycles.samples=32;sc.cycles.use_denoising=True
    sc.render.resolution_x=1400;sc.render.resolution_y=1050;sc.render.resolution_percentage=100
    sc.world=bpy.data.worlds.new('Shop_Studio');sc.world.color=(.28,.28,.28)
    sc.view_settings.view_transform='AgX'
    palette={'Ochre':(.46,.37,.24),'Cream':(.67,.59,.43),'Teal':(.19,.28,.25),'Brick':(.36,.19,.13),'Wood':(.19,.105,.05),'Metal':(.075,.085,.08),'Ink':(.055,.065,.055),'Paper':(.73,.66,.48),'Red':(.40,.12,.085),'Blue':(.13,.23,.27),'Glass':(.45,.61,.56),'Shadow':(.16,.145,.12),'Rust':(.25,.105,.045),'Roof':(.23,.225,.20)}
    mats={}
    for key,color in palette.items():
        mat=bpy.data.materials.new('Shop_'+key);mat.use_nodes=True;mat.diffuse_color=(*color,1)
        bs=mat.node_tree.nodes['Principled BSDF'];bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=.85
        if key=='Glass':
            bs.inputs['Alpha'].default_value=.16;bs.inputs['Roughness'].default_value=.24
            mat.diffuse_color=(*color,.16);mat.surface_render_method='DITHERED';mat.use_backface_culling=True
        mats[key]=mat
    font=bpy.data.fonts.load('C:/Windows/Fonts/simhei.ttf')
    root=bpy.data.objects.new(name,None);sc.collection.objects.link(root)
    root['non_enterable']=True;root['origin']='front facade bottom center';root['front']='Blender -Y / Godot +Z'

def box(name,pos,size,mat='Wood',bevel=0,group='Shopfront'):
    bpy.ops.mesh.primitive_cube_add(size=1,location=pos);ob=bpy.context.object;ob.name=name;ob.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.parent=root;ob.data.materials.append(mats[mat]);ob['group']=group
    if bevel:
        mod=ob.modifiers.new('SoftEdges','BEVEL');mod.width=bevel;mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob

def cyl(name,pos,radius,depth,mat='Metal',vertices=10,group='Shopfront'):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=pos)
    ob=bpy.context.object;ob.name=name;ob.parent=root;ob.data.materials.append(mats[mat]);ob['group']=group
    return ob

def text(name,value,pos,size,mat='Ink',max_width=None):
    curve=bpy.data.curves.new(name,'FONT');curve.body=value;curve.font=font;curve.size=size;curve.align_x='CENTER';curve.align_y='CENTER';curve.resolution_u=2
    ob=bpy.data.objects.new(name,curve);bpy.context.scene.collection.objects.link(ob);ob.location=pos;ob.rotation_euler.x=math.pi/2;ob.parent=root
    curve.materials.append(mats[mat]);bpy.context.view_layer.update()
    if max_width and ob.dimensions.x>max_width:ob.scale*=max_width/ob.dimensions.x
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
    bpy.ops.object.convert(target='MESH');ob=bpy.context.object
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True);ob['group']='Lettering'
    return ob

def patch(name,x,z,scale=.25,mat='Cream'):
    pts=[(-.7,-.5),(.5,-.48),(.8,.1),(.25,.6),(-.4,.5),(-.8,.1)]
    mesh=bpy.data.meshes.new(name);mesh.from_pydata([(x+a*scale,-.008,z+b*scale) for a,b in pts],[],[list(range(len(pts)))]);mesh.update()
    ob=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(ob);ob.parent=root;mesh.materials.append(mats[mat]);ob['group']='Shopfront'

def shell(height,paint,openings):
    box('SolidBackgroundMass',(0,2.8,(height-.12)/2),(6,4.4,height-.12),'Shadow',group='Shell')
    box('RoofCap',(0,2.5,height-.06),(6,5,.12),'Roof',group='Shell')
    for side in [-1,1]:box('SideReturn',(side*2.94,.36,(height-.12)/2),(.12,.48,height-.12),paint,group='Shell')
    # Front wall consists only of piers, sills and header; shallow display wells behind.
    box('FacadeHeader',(0,.06,(height-.12+2.65)/2),(6,.12,height-.12-2.65),paint,group='Shell')
    last=-3
    for x,w,z0,z1,kind in sorted(openings):
        left,right=x-w/2,x+w/2
        if left>last:box('FacadePier',((last+left)/2,.06,1.325),(left-last,.12,2.65),paint,group='Shell')
        if z0>0:box('WindowApron',(x,.06,z0/2),(w,.12,z0),paint,group='Shell')
        if z1<2.65:box('WindowHeader',(x,.06,(z1+2.65)/2),(w,.12,2.65-z1),paint,group='Shell')
        last=right
    if last<3:box('FacadePier',((last+3)/2,.06,1.325),(3-last,.12,2.65),paint,group='Shell')
    for x,z,s in [(-2.8,.40,.18),(2.8,1.25,.17),(-2.5,height-.3,.25),(2.4,height-.2,.13)]:patch('FadedPlaster',x,z,s)
    # Rusted downpipe stops at the ground and does not create an entry.
    cyl('DrainPipe',(2.83,-.065,(height-.2)/2),.027,height-.2,'Metal',8)
    for z in [.35,1.8,2.7]:box('RustPipeBand',(2.83,-.075,z),(.075,.07,.06),'Rust',.003)

def window(x,width,z0=.4,z1=2.6,color='Wood'):
    for px in [x-width/2+.035,x+width/2-.035]:box('WindowJamb',(px,-.025,(z0+z1)/2),(.07,.09,z1-z0),color)
    for z in [z0+.035,z1-.035]:box('WindowRail',(x,-.025,z),(width-.14,.09,.07),color)
    box('WindowMullion',(x,-.035,(z0+z1)/2),(.045,.09,z1-z0-.14),color)
    box('WindowSill',(x,-.08,z0-.02),(width+.06,.24,.08),'Roof',.005)
    box('WindowGlass',(x,.005,(z0+z1)/2),(width-.10,.006,z1-z0-.10),'Glass',group='Glazing')

def closed_door(x,width,color):
    box('ClosedDoorLeaf',(x,.01,1.25),(width,.06,2.5),color,group='ClosedDoor')
    box('DoorGlassInset',(x,-.024,1.68),(width-.16,.007,1.40),'Blue',group='ClosedDoor')
    for z in [.16,.97,2.45]:box('DoorRail',(x,-.04,z),(width-.02,.055,.08),'Wood',group='ClosedDoor')
    box('DoorPull',(x+width*.32,-.085,1.08),(.025,.055,.27),'Metal',.006,group='ClosedDoor')
    text('DoorNotice','营业中',(x,-.034,1.77),.14,'Paper',width-.18)

def sign(title,subtitle,z,background='Paper',ink='Ink'):
    box('SignBacking',(0,-.11,z),(5.6,.16,.66),'Wood',.015)
    box('SignFace',(0,-.196,z),(5.43,.015,.51),background)
    text('ShopTitle',title,(0,-.208,z+.10),.42,ink,4.9)
    if subtitle:text('ShopSubtitle',subtitle,(0,-.209,z-.19),.13,ink,4.8)
    # Small contrasting paint chips at corners of the faded sign.
    for xx,zz in [(-2.52,-.16),(2.45,.17),(-2.25,.18)]:box('SignPaintWear',(xx,-.207,z+zz),(.16,.002,.035),'Cream')

def awning(center,width,z,depth,color1,color2):
    count=12
    for i in range(count):
        xx=center-width/2+(i+.5)*width/count
        ob=box('AwningStripe',(xx,-depth/2,z-.07),(width/count,depth,.035),color1 if i%2 else color2)
        ob.rotation_euler.x=.12;bpy.context.view_layer.objects.active=ob;bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
        box('AwningValance',(xx,-depth+.01,z-.16),(width/count,.035,.18),color1 if i%2 else color2)
    for xx in [center-width/2+.04,center+width/2-.04]:box('AwningBracket',(xx,-depth/2,z-.16),(.025,depth,.025),'Metal')

def merge_groups(name):
    for group in ['Shell','Shopfront','Display','Glazing','ClosedDoor','Lettering']:
        obs=[o for o in root.children if o.type=='MESH' and o.get('group')==group]
        if not obs:continue
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs:o.select_set(True)
        bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();ob=bpy.context.object;ob.name=name+'_'+group
        bpy.context.view_layer.update();matrix=ob.matrix_local.copy()
        for v in ob.data.vertices:v.co=matrix@v.co
        ob.location=(0,0,0);ob.rotation_euler=(0,0,0);ob.scale=(1,1,1)

def aim(ob,p):ob.rotation_euler=(Vector(p)-ob.location).to_track_quat('-Z','Y').to_euler()
def studio(target,scale,loc):
    sc=bpy.context.scene
    for name,pos,power in [('Key',(-4,-6,8),1200),('Fill',(6,-2,7),800)]:
        data=bpy.data.lights.new(name,'AREA');data.energy=power;data.size=6;data.color=(1,.88,.73)
        ob=bpy.data.objects.new('Preview_'+name,data);sc.collection.objects.link(ob);ob.location=pos;aim(ob,target)
    sun=bpy.data.lights.new('Sun','SUN');sun.energy=1.2;sun.angle=.2
    ob=bpy.data.objects.new('Preview_Sun',sun);sc.collection.objects.link(ob);ob.rotation_euler=(.4,-.3,-.4)
    bpy.ops.object.camera_add(location=loc);cam=bpy.context.object;cam.name='Preview_Camera';aim(cam,target);cam.data.type='ORTHO';cam.data.ortho_scale=scale;sc.camera=cam

def save(name,height,placement,description):
    merge_groups(name);bpy.context.view_layer.update()
    meshes=[o for o in root.children if o.type=='MESH']
    for o in meshes:o.data.calc_loop_triangles()
    triangles=sum(len(o.data.loop_triangles) for o in meshes)
    assert triangles<14000,(name,triangles)
    rec={'name':name,'building_size_m':[6,5,height],'origin':'front bottom center','front':'Blender -Y / Godot +Z','non_enterable':True,'display_depth_m':.6,'description':description,'placement_blender':[placement,10.15,0],'nodes':[root.name]+[o.name for o in meshes],'triangles':triangles,'mesh_count':len(meshes),'collision_boxes':[{'name':name+'_Blocker','center':[0,2.5,height/2],'size':[6,5,height]}]}
    records.append(rec)
    bpy.ops.object.select_all(action='DESELECT');root.select_set(True)
    for o in meshes:o.select_set(True)
    bpy.context.view_layer.objects.active=root
    bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Shops'/f'{name}.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
    studio((0,.6,1.8),9.3,(8,-12,7))
    folder=OUT/'Assets/Shops'/name;folder.mkdir(parents=True,exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(folder/f'{name}.blend'))
    bpy.context.scene.render.filepath=str(OUT/'Previews'/f'{name}.png');bpy.ops.render.render(write_still=True)
    print('SHOP_OK',name,triangles)

setup('GroceryStoreFacade')
shell(3.8,'Ochre',[(-2.05,1.05,0,2.5,'door'),(.70,3.65,.40,2.6,'window')])
closed_door(-2.05,1.05,'Wood');window(.70,3.65)
for row,z in enumerate([.62,1.13,1.64]):
    box('GroceryShelf',(.70,.29,z),(3.42,.43,.045),'Wood',group='Display')
    for i in range(11):
        xx=-.77+i*.29;h=.20+(i%3)*.045
        box('GoodsCarton',(xx,.22,z+.025+h/2),(.19,.18,h),['Paper','Teal','Brick'][i%3],.005,group='Display')
        box('GoodsLabel',(xx,.124,z+.04+h/2),(.13,.003,.07),'Cream',group='Display')
sign('邻里杂货','日用 · 粮油 · 百货',3.17)
# A pair of cartons is part of this shopfront, not a street-prop batch.
for xx,yy,z,size in [(-2.65,-.28,.22,(.44,.45,.44)),(-2.25,-.26,.15,(.34,.4,.3))]:
    box('ShopCarton',(xx,yy,z),size,'Ochre',.01)
    box('CartonTape',(xx,yy,z+size[2]/2+.001),(.055,size[1]-.02,.002),'Paper')
save('GroceryStoreFacade',3.8,-6,'Faded timber sign; stocked shallow shop window; two cartons; closed entrance')

setup('RestaurantFacade')
shell(4.4,'Brick',[(-1.85,2.1,.45,2.6,'window'),(0,1.1,0,2.5,'door'),(1.85,2.1,.45,2.6,'window')])
closed_door(0,1.1,'Teal')
for x in [-1.85,1.85]:
    window(x,2.1,.45,2.6,'Wood')
    box('DisplayTableTop',(x,.30,.79),(1.25,.44,.06),'Wood',.01,group='Display')
    for dx in [-.48,.48]:box('DisplayTableLeg',(x+dx,.33,.48),(.06,.06,.56),'Wood',group='Display')
    for dx in [-.70,.70]:
        box('DisplayChairSeat',(x+dx,.24,.48),(.32,.34,.04),'Teal',group='Display')
        box('DisplayChairBack',(x+dx,.41,.68),(.32,.035,.35),'Wood',group='Display')
    box('MenuBoard',(x,.52,1.70),(.8,.025,.58),'Paper',group='Display')
    text('WindowMenu','家常便饭',(x,.499,1.73),.15,'Ink',.7)
sign('家常小馆','面食 · 盖饭',3.65,'Paper','Red')
awning(0,5.8,2.88,.9,'Brick','Cream')
save('RestaurantFacade',4.4,0,'Brick-red facade; striped canopy; two shallow table/chair displays; closed central door')

setup('BarberShopFacade')
shell(4.05,'Teal',[(-.70,3.75,.35,2.6,'window'),(2.08,1.05,0,2.5,'door')])
closed_door(2.08,1.05,'Wood');window(-.70,3.75,.35,2.6,'Cream')
for xx in [-1.55,.05]:
    box('MirrorFrame',(xx,.55,1.70),(.85,.035,1.35),'Wood',group='Display')
    box('MirrorSurface',(xx,.526,1.70),(.72,.01,1.20),'Blue',group='Display')
    cyl('BarberChairBase',(xx,.27,.39),.20,.05,'Metal',12,'Display')
    cyl('BarberChairPump',(xx,.27,.51),.06,.20,'Metal',10,'Display')
    box('BarberSeat',(xx,.27,.64),(.48,.4,.10),'Red',.018,group='Display')
    box('BarberBack',(xx,.44,.94),(.48,.08,.52),'Red',.018,group='Display')
    for dx in [-.28,.28]:box('BarberArm',(xx+dx,.27,.84),(.05,.35,.05),'Wood',.008,group='Display')
sign('老街理发','理发 · 修面',3.30,'Cream','Teal')
# Small traditional striped pole fixed to the facade.
box('PoleBracket',(1.35,-.15,2.08),(.06,.30,.045),'Metal')
for i in range(9):cyl('BarberPoleStripe',(1.35,-.30,1.68+i*.09),.10,.09,['Red','Paper','Blue'][i%3],12)
for z in [1.61,2.47]:cyl('BarberPoleCap',(1.35,-.30,z),.125,.06,'Metal',12)
save('BarberShopFacade',4.05,6,'Grey-green facade; vintage lettering and striped pole; two display barber chairs; closed right door')

manifest={'stage':2,'street_length_m':60,'shop_count':3,'frontage_width_m':18,'front_line_blender_y':10.15,'assets':records,'note':'Opaque background mass and full-building blocker; display wells only 0.6 m deep. No enterable interiors. Gameplay restrictions tested in stage 5.'}
(OUT/'Validation/shops_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Street_Stage1.blend'))
scene=bpy.context.scene
for rec in records:
    name=rec['name'];path=OUT/'Assets/Shops'/name/f'{name}.blend'
    with bpy.data.libraries.load(str(path),link=False) as (src,dst):dst.objects=[n for n in src.objects if n==name or n.startswith(name+'_')]
    for ob in dst.objects:scene.collection.objects.link(ob)
    roots=[o for o in dst.objects if o.parent is None];assert len(roots)==1
    roots[0].location=rec['placement_blender']
bpy.ops.object.select_all(action='DESELECT')
for ob in scene.objects:
    if ob.type in {'MESH','EMPTY'}:ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Street_Stage2.glb'),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)
cam=scene.camera;cam.location=(20,-25,20);aim(cam,(0,6.5,1));cam.data.type='ORTHO';cam.data.ortho_scale=66
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Street_Stage2.blend'))
scene.render.filepath=str(OUT/'Previews/Street_60m_Shops.png');bpy.ops.render.render(write_still=True)
cam.location=(12,-14,11);aim(cam,(0,10.4,1.7));cam.data.ortho_scale=22.5
scene.render.filepath=str(OUT/'Previews/Shops_Row.png');bpy.ops.render.render(write_still=True)
print('STREET_STAGE2_OK')
