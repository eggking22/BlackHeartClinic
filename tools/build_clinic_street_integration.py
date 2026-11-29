"""Approved integration milestone 1: existing clinic + facade + removable ceiling.

Preserves the approved Street_Stage3 and every original furniture/module file.
Blender metres: +Y north, +Z up. No background-neighbourhood work in this milestone.
"""
import bpy, json, math
from pathlib import Path
from mathutils import Vector

BASE = Path(__file__).resolve().parents[1]
PROJECT = BASE / 'Clinic_Project'
STREET = PROJECT / 'Street'
OUT = PROJECT / 'Integration'
for folder in ['Assets', 'Exports', 'Previews', 'Validation']:
    (OUT / folder).mkdir(parents=True, exist_ok=True)
arch = {r['name']: r for r in json.loads((PROJECT / 'Modular/Validation/architecture_manifest.json').read_text())['assets']}
furn = {r['name']: r for r in json.loads((PROJECT / 'Validation/furniture_manifest.json').read_text())['assets']}
bpy.ops.wm.open_mainfile(filepath=str(STREET / 'Street_Stage3.blend'))
sc = bpy.context.scene
sc.name = 'Clinic_Street_Integrated'
sc.unit_settings.system = 'METRIC'
sc.unit_settings.scale_length = 1
templates, placements, assets, collision_records = {}, [], [], []
collections = {}
for name in ['Clinic_Floor', 'Clinic_Walls', 'Clinic_Furniture', 'Clinic_Entrance',
             'Clinic_Facade', 'Clinic_Ceiling', 'Clinic_Roof', 'Clinic_Lighting']:
    col = bpy.data.collections.new(name)
    sc.collection.children.link(col)
    collections[name] = col

def move_collection(ob, collection):
    for col in list(ob.users_collection): col.objects.unlink(ob)
    collections[collection].objects.link(ob)

def load_template(name, path, nodes):
    with bpy.data.libraries.load(str(path), link=False) as (src, dst):
        assert set(nodes).issubset(set(src.objects)), (name, 'missing source nodes')
        dst.objects = nodes
    objects = [ob for ob in dst.objects if ob]
    templates[name] = objects
    return objects

def place(name, position, angle=0, collection='Clinic_Walls', label=None):
    mapping = {ob: ob.copy() for ob in templates[name]}
    for src, ob in mapping.items():
        collections[collection].objects.link(ob)
        ob.hide_render = False
        ob.hide_set(False)
        if src.parent in mapping: ob.parent = mapping[src.parent]
    root = next(ob for ob in mapping.values() if ob.parent is None)
    root.name = label or f'{name}_Placed_{sum(r["asset"] == name for r in placements):02d}'
    root.location = position
    root.rotation_euler = (0, 0, angle)
    root.scale = (1, 1, 1)
    placements.append({'asset': name, 'node': root.name, 'position_blender': list(position), 'rotation_z': angle})
    return root

for name in ['FloorTile', 'WallSegment', 'WallCorner', 'WallWithDoor', 'DoorFrame', 'Door']:
    load_template(name, PROJECT / f'Modular/Assets/Architecture/{name}/{name}.blend', arch[name]['nodes'])
for name, category in [('MedicineCabinet', 'MedicineCabinet'), ('DoctorDesk', 'DoctorDesk'), ('DoctorChair', 'Chair'), ('PatientChair', 'Chair')]:
    load_template(name, PROJECT / f'Assets/{category}/{name}.blend', furn[name]['nodes'])

# Keep the existing material language; new parts use a small shared palette.
def material(name, color, rough=.8, metallic=0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.diffuse_color = (*color, 1)
    bs = mat.node_tree.nodes['Principled BSDF']
    bs.inputs['Base Color'].default_value = (*color, 1)
    bs.inputs['Roughness'].default_value = rough
    bs.inputs['Metallic'].default_value = metallic
    return mat

mats = {key: bpy.data.materials['Modular_' + key] for key in ['Plaster', 'Green', 'Wood', 'Trim', 'Glass']}
mats.update({
    'Ivory': material('Clinic_CeilingIvory', (.64,.61,.51)),
    'Canvas': material('Clinic_AwningGreen', (.12,.23,.17)),
    'CanvasLight': material('Clinic_AwningFaded', (.38,.44,.30)),
    'Sign': material('Clinic_SignEnamel', (.70,.62,.43)),
    'Red': material('Clinic_OxideRed', (.38,.10,.055)),
    'Metal': material('Clinic_PaintedMetal', (.12,.15,.13), .7, .3),
    'Roof': material('Clinic_RoofConcrete', (.26,.27,.23)),
    'Patch': material('Clinic_ExposedPlaster', (.48,.44,.34)),
    'Light': material('Clinic_WarmDiffuser', (.83,.79,.64)),
})
mats['Light'].node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value = (.95,.88,.69,1)
mats['Light'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = 2
font = bpy.data.fonts.load('C:/Windows/Fonts/simhei.ttf')
current = None
asset_collision = []

def empty(name, collection, parent=None, loc=(0,0,0)):
    ob = bpy.data.objects.new(name, None)
    collections[collection].objects.link(ob)
    ob.parent = parent
    ob.location = loc
    ob.empty_display_size = .15
    return ob

def begin(name, collection='Clinic_Facade'):
    global current, asset_collision
    current = empty(name, collection)
    current['units'] = 'meters'
    current['origin'] = 'bottom centre; wall modules origin on inner north-facing plane'
    current['front'] = 'Blender +Y / Godot -Z'
    asset_collision = []
    return current

def box(name, loc, dims, key, bevel=0, collision=False):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    ob = bpy.context.object
    ob.name = current.name + '_' + name
    ob.dimensions = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    move_collection(ob, current.users_collection[0].name)
    ob.parent = current
    ob.data.materials.append(mats[key])
    if key in ['Plaster','Green','Wood']:
        for poly in ob.data.polygons:
            for li in poly.loop_indices:
                p = ob.data.vertices[ob.data.loops[li].vertex_index].co + ob.location
                ob.data.uv_layers.active.data[li].uv = (p.x + .5, p.z)
    if bevel:
        mod = ob.modifiers.new('OneSegmentEdge', 'BEVEL')
        mod.width = bevel
        mod.segments = 1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    if collision: asset_collision.append({'node': ob.name, 'center': list(loc), 'size': list(dims)})
    return ob

def beam(name, a, b, radius, key='Metal'):
    a,b = Vector(a),Vector(b)
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=radius, depth=(b-a).length, location=(a+b)/2)
    ob=bpy.context.object
    ob.name=current.name+'_'+name
    ob.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    move_collection(ob,current.users_collection[0].name)
    ob.parent=current
    ob.data.materials.append(mats[key])
    return ob

def text_mesh(name, text, loc, size, key='Trim'):
    curve=bpy.data.curves.new(name,'FONT')
    curve.body=text;curve.font=font;curve.size=size
    curve.align_x='CENTER';curve.align_y='CENTER';curve.resolution_u=2
    ob=bpy.data.objects.new(current.name+'_'+name,curve)
    current.users_collection[0].objects.link(ob)
    ob.parent=current;ob.location=loc;ob.rotation_euler=(math.pi/2,0,math.pi)
    curve.materials.append(mats[key])
    bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
    bpy.ops.object.convert(target='MESH');bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    return ob

def bounds(root):
    bpy.context.view_layer.update()
    points=[ob.matrix_world@Vector(v) for ob in [root]+list(root.children_recursive) if ob.type=='MESH' for v in ob.bound_box]
    return [[min(p[k] for p in points) for k in range(3)], [max(p[k] for p in points) for k in range(3)]]

def export_selected(path, objects):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in objects: ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,use_active_scene=True,export_yup=True,export_extras=True)

def save_asset():
    objects=[current]+list(current.children_recursive)
    lo,hi=bounds(current)
    meshes=[ob for ob in objects if ob.type=='MESH']
    for ob in meshes: ob.data.calc_loop_triangles()
    rec={'name':current.name,'dimensions_m':[hi[k]-lo[k] for k in range(3)],'bounds_local':[lo,hi],
         'nodes':[ob.name for ob in objects],'mesh_count':len(meshes),'triangles':sum(len(ob.data.loop_triangles) for ob in meshes),
         'collision_boxes':list(asset_collision)}
    current['collision_boxes_json']=json.dumps(asset_collision)
    assets.append(rec)
    folder=OUT/'Assets'/current.name;folder.mkdir(exist_ok=True)
    asset_scene=bpy.data.scenes.new(current.name+'_Asset')
    asset_scene.unit_settings.system='METRIC';asset_scene.unit_settings.scale_length=1
    for ob in objects:asset_scene.collection.objects.link(ob)
    bpy.data.libraries.write(str(folder/(current.name+'.blend')), {asset_scene}, path_remap='ABSOLUTE', fake_user=True)
    bpy.data.scenes.remove(asset_scene)
    export_selected(OUT/'Exports'/(current.name+'.glb'),objects)
    return current

# New 3 m window module replaces the three front-left wall cells. No opaque wall behind its glass.
begin('WallWithWindow','Clinic_Walls')
for label,x0,x1,z0,z1,key in [
    ('Lower',-1.5,1.5,0,1.05,'Green'),('BelowSill',-1.5,1.5,1.05,1.25,'Plaster'),
    ('Upper',-1.5,1.5,2.50,4,'Plaster'),('LeftPier',-1.5,-1.18,1.25,2.5,'Plaster'),('RightPier',1.18,1.5,1.25,2.5,'Plaster')]:
    box(label,((x0+x1)/2,.075,(z0+z1)/2),(x1-x0,.15,z1-z0),key,collision=True)
for x in [-1.15,1.15]:box('Jamb',(x,.075,1.875),(.06,.19,1.25),'Wood',collision=True)
for z in [1.28,2.47]:box('FrameRail',(0,.075,z),(2.24,.19,.06),'Wood',collision=True)
for x in [-.56,0,.56]:box('Mullion',(x,.075,1.875),(.035,.09,1.13),'Wood')
box('Glass',(0,.075,1.875),(2.24,.008,1.13),'Glass',collision=True)
box('WindowSill',(0,.10,1.23),(2.48,.33,.04),'Trim',.008,True)
for z,h in [(.055,.11),(1.055,.045)]:box('InteriorTrim',(0,-.01,z),(3,.02,h),'Trim')
save_asset();current.location=(-1.5,0,0)

begin('ClinicAwning')
current['origin']='wall mount datum; front valance bottom z=0'
# Applied sloping canvas strips; high enough for both door leaves and pedestrians.
for i in range(20):
    ob=box('Canvas_%02d'%i,(-2.945+i*.31,.56,.30),(.31,1.16,.035),'CanvasLight' if i%5==0 else 'Canvas')
    ob.rotation_euler.x=math.radians(-12)
    bpy.context.view_layer.objects.active=ob;bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
    box('Valance_%02d'%i,(-2.945+i*.31,1.12,.105),(.31,.035,.21),'CanvasLight' if i%5==0 else 'Canvas')
beam('FrontBar',(-3.1,1.1,.20),(3.1,1.1,.20),.025)
for x in [-2.85,0,2.85]:
    beam('WallBracket',(x,.02,.10),(x,1.08,.20),.018)
    beam('Brace',(x,.02,0),(x,.78,.22),.018)
save_asset();current.location=(0,.17,2.72)

begin('ClinicSign')
box('Backing',(0,0,.38),(5.10,.10,.76),'Trim',.015)
box('Enamel',(0,.057,.38),(4.94,.018,.60),'Sign',.008)
text_mesh('Title','社区诊所',(-.38,.071,.40),.49)
box('CrossHorizontal',(1.90,.075,.39),(.43,.012,.14),'Red')
box('CrossVertical',(1.90,.075,.39),(.14,.014,.43),'Red')
for x in [-2.39,2.39]:
    for z in [.14,.62]:box('Bolt',(x,.072,z),(.026,.012,.026),'Metal',.005)
for x,z,w in [(-2.10,.12,.28),(.72,.66,.38),(2.17,.14,.19)]:box('PaintWear',(x,.068,z),(w,.003,.025),'Patch')
save_asset();current.location=(0,.20,3.18)

begin('ClinicFacadeTrim')
for x in [-3.075,3.075]:
    box('CornerPier',(x,.10,2),(.15,.22,4),'Plaster')
    box('PierFoot',(x,.10,.12),(.17,.24,.24),'Roof',.005)
box('Cornice',(0,.12,4.065),(6.34,.36,.13),'Ivory',.008)
beam('Downpipe',(2.98,.26,.08),(2.98,.26,3.95),.035)
for z in [.35,1.6,2.75]:box('PipeClip',(2.98,.26,z),(.09,.09,.023),'Metal')
box('NumberPlate',(-2.83,.167,2.13),(.20,.025,.28),'Canvas')
text_mesh('Number','18',(-2.83,.183,2.13),.10,'Sign')
# Sparse irregular chipped paint, kept flush to the exterior face.
for i,(x,z,w,h) in enumerate([(-2.7,.24,.23,.10),(-2.4,.58,.16,.07),(-.30,.25,.19,.12),(.14,1.70,.11,.18),(2.79,.43,.14,.09)]):
    pts=[(x-w/2,.151,z),(x-w*.26,.151,z+h*.45),(x+w*.14,.151,z+h*.5),
         (x+w/2,.151,z-h*.10),(x+w*.15,.151,z-h*.5),(x-w*.41,.151,z-h*.34)]
    mesh=bpy.data.meshes.new('PaintChip');mesh.from_pydata(pts,[],[tuple(range(6))]);mesh.materials.append(mats['Patch'])
    ob=bpy.data.objects.new('ClinicFacadeTrim_PaintChip_%02d'%i,mesh);current.users_collection[0].objects.link(ob);ob.parent=current
save_asset()

begin('ClinicThreshold','Clinic_Entrance')
box('Slab',(0,.075,-.04),(2.20,.15,.08),'Roof',collision=True)
save_asset();current.location=(1.5,0,0)

begin('CeilingTile','Clinic_Ceiling')
box('Panel',(0,0,.06),(1,1,.12),'Ivory',collision=True)
save_asset()
templates['CeilingTile']=[current]+list(current.children_recursive)
ceiling_template=current

begin('RoofTile','Clinic_Roof')
box('Slab',(0,0,.04),(1,1,.08),'Roof',collision=True)
save_asset()
templates['RoofTile']=[current]+list(current.children_recursive)
roof_template=current

begin('CeilingLight','Clinic_Ceiling')
box('Housing',(0,0,.035),(1.16,.24,.07),'Metal',.006)
for y in [-.065,.065]:box('Diffuser',(0,y,.014),(1.04,.04,.028),'Light',.008)
save_asset()
templates['CeilingLight']=[current]+list(current.children_recursive)
light_template=current

# Assemble fixed north frontage, south/back wall, two side walls and outside corner fillers.
for x in range(-3,3):
    for row in range(4):
        p=(x+.5,-row-.5,0)
        place('FloorTile',p,collection='Clinic_Floor')
        place('CeilingTile',(p[0],p[1],4),collection='Clinic_Ceiling')
        place('RoofTile',(p[0],p[1],4.12),collection='Clinic_Roof')
for x in range(-3,3):place('WallSegment',(x+.5,-4,0),math.pi,label='Clinic_SouthWall_%02d'%(x+3))
for row in range(4):
    place('WallSegment',(-3,-row-.5,0),math.pi/2,label='Clinic_WestWall_%02d'%row)
    place('WallSegment',(3,-row-.5,0),-math.pi/2,label='Clinic_EastWall_%02d'%row)
for x,y,a in [(3,0,0),(-3,0,math.pi/2),(-3,-4,math.pi),(3,-4,-math.pi/2)]:place('WallCorner',(x,y,0),a)
place('WallWithDoor',(1.5,0,0),collection='Clinic_Entrance',label='Clinic_EntryWall')
place('DoorFrame',(1.5,0,0),collection='Clinic_Entrance',label='Clinic_DoorFrame')
door=place('Door',(1.5,0,0),collection='Clinic_Entrance',label='Clinic_Door')
layout={'MedicineCabinet':((-2.76,-1.70,0),math.pi/2),'DoctorDesk':((-.6,-1.72,0),0),
        'DoctorChair':((-.6,-2.56,0),math.pi),'PatientChair':((-.6,-.73,0),0)}
furniture_roots={}
for name,(p,a) in layout.items():furniture_roots[name]=place(name,p,a,'Clinic_Furniture',label='Clinic_'+name)
for x in [-1.5,1.5]:place('CeilingLight',(x,-2,3.91),collection='Clinic_Ceiling')

begin('ClinicRoofEdge','Clinic_Roof')
for y in [.075,-4.075]:box('FrontBackRoofEdge',(0,y,.10),(6.30,.15,.20),'Roof',collision=True)
for x in [-3.075,3.075]:box('SideRoofEdge',(x,-2,.10),(.15,4,.20),'Roof',collision=True)
save_asset();current.location=(0,0,4)

# Small ceiling/wall junction trim, deliberately separate from the walls.
begin('ClinicCeilingTrim','Clinic_Ceiling')
for y in [-.035,-3.965]:box('FrontBackTrim',(0,y,.025),(6,.07,.05),'Ivory')
for x in [-2.965,2.965]:box('SideTrim',(x,-2,.025),(.07,3.86,.05),'Ivory')
save_asset();current.location=(0,0,3.95)

# Remove construction-only templates, preserving all placed instances and original data files.
for obs in templates.values():
    for ob in obs:
        if ob.name in bpy.data.objects:bpy.data.objects.remove(ob,do_unlink=True)

# Consolidate identical imported materials/images by original name; source files remain untouched.
for mat in list(bpy.data.materials):
    base=mat.name.rsplit('.',1)[0]
    if mat.name[-3:].isdigit() and base in bpy.data.materials:
        mat.user_remap(bpy.data.materials[base])
for im in bpy.data.images:
    if im.source=='FILE' and not im.packed_file:im.pack()

def add_collision(name,parent,center,size,dynamic=False):
    collision_records.append({'name':name,'parent':parent.name,'center_blender':center,'size_blender':size,'dynamic':dynamic})

for r in placements:
    root=bpy.data.objects[r['node']]
    if r['asset'] in arch:
        for c in arch[r['asset']]['collision_boxes']:
            if r['asset']=='Door':
                suffix=c['parent'].split('_')[-1]
                hinge=next(ob for ob in root.children if 'Hinge_'+suffix in ob.name)
                add_collision(root.name+'_'+c['node'],hinge,c['center_blender'],c['size_blender'],True)
            else:add_collision(root.name+'_'+c['node'],root,c['center_blender'],c['size_blender'])
    elif r['asset'] in furn:
        for c in furn[r['asset']]['collision_local_blender']:add_collision(root.name+'_'+c['name'],root,c['center'],c['size'])
    else:
        rec=next(a for a in assets if a['name']==r['asset'])
        for c in rec['collision_boxes']:add_collision(root.name+'_'+c['node'],root,c['center'],c['size'])
for a in assets:
    root=bpy.data.objects.get(a['name'])
    if root:
        for c in a['collision_boxes']:add_collision(c['node'],root,c['center'],c['size'])

# Wireframe collision proxies carry actual primitive dimensions into GLB extras.
# Hidden in renders and excluded from visual GLB; separately exported for the later Godot test stage.
collision_collection=bpy.data.collections.new('Clinic_CollisionDesign')
sc.collection.children.link(collision_collection)
for c in collision_records:
    ob=bpy.data.objects.new('Collider_'+c['name'],None)
    collision_collection.objects.link(ob);ob.parent=bpy.data.objects[c['parent']]
    ob.location=c['center_blender'];ob.empty_display_type='CUBE';ob.empty_display_size=.5
    ob.scale=c['size_blender'];ob.hide_render=True
    ob['shape']='BoxShape3D';ob['size_blender']=c['size_blender'];ob['dynamic']=c['dynamic']
collision_collection.hide_viewport=True

# Preview lighting only; game lighting belongs to the later Godot integration milestone.
for ob in list(sc.objects):
    if ob.type=='LIGHT':bpy.data.objects.remove(ob,do_unlink=True)
def aim(ob,target):ob.rotation_euler=(Vector(target)-ob.location).to_track_quat('-Z','Y').to_euler()
for x in [-1.5,1.5]:
    data=bpy.data.lights.new('ClinicPreviewLight','AREA');data.energy=110;data.shape='RECTANGLE';data.size=1.05;data.size_y=.20;data.color=(1,.90,.73)
    ob=bpy.data.objects.new('ClinicPreviewLight',data);collections['Clinic_Lighting'].objects.link(ob);ob.location=(x,-2,3.88)
sun=bpy.data.lights.new('Preview_Sun','SUN');sun.energy=2;sun.angle=.20;sun.color=(1,.86,.68)
ob=bpy.data.objects.new('Preview_Sun',sun);collections['Clinic_Lighting'].objects.link(ob);ob.rotation_euler=(math.radians(33),math.radians(-28),math.radians(145))
sc.world.use_nodes=True
sc.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.52,.61,.70,1)
sc.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.45
sc.render.engine='CYCLES';sc.cycles.samples=32;sc.cycles.use_denoising=True
sc.render.resolution_x=1440;sc.render.resolution_y=1000;sc.render.resolution_percentage=100
sc.view_settings.view_transform='AgX'
sc.render.image_settings.file_format='PNG'

furniture_info=[]
for name,root in furniture_roots.items():
    furniture_info.append({'name':name,'node':root.name,'position_blender':list(root.location),'rotation_z':root.rotation_euler.z,'world_bounds':bounds(root)})
rear=(layout['DoctorChair'][0][1]-.35)-(-3.98)
aisle=2.98-(layout['DoctorDesk'][0][0]+.8)
assert rear>=1 and aisle>=1.2
manifest={'milestone':1,'room_m':[6,4,4],'street_length_m':60,'entry_blender':[1.5,0,0],
    'door_clear_m':[2.2,2.5],'ceiling_underside_m':4,'awning_min_clearance_m':bounds(bpy.data.objects['ClinicAwning'])[0][2],
    'doctor_rear_collision_clearance_m':rear,'east_main_aisle_m':aisle,
    'assets':assets,'placements':placements,'furniture':furniture_info,'collisions':collision_records,
    'ceiling_collection':'Clinic_Ceiling','roof_collection':'Clinic_Roof',
    'remaining':'Neighbourhood/background enclosure is milestone 2. Godot player collision testing is milestone 3.',
    'source_street':'Clinic_Project/Street/Street_Stage3.blend'}
(OUT/'Validation/integration_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
visuals=[ob for ob in sc.objects if ob.type in {'MESH','EMPTY'} and not ob.name.startswith('Collider_')]
export_selected(OUT/'Exports/Clinic_Street_Integrated.glb',visuals)
clinic_visuals=[ob for col in collections.values() for ob in col.objects if ob.type in {'MESH','EMPTY'}]
export_selected(OUT/'Exports/Clinic_Integrated.glb',clinic_visuals)

cam=sc.camera;cam.data.type='PERSP';cam.data.lens=42;cam.location=(8,12,6.3);aim(cam,(0,0,1.8))
cam.data.clip_end=250
# Useful opening viewport; all permanent geometry visible in the saved assembly.
for screen in bpy.data.screens:
    for area in screen.areas:
        if area.type=='VIEW_3D':
            area.spaces.active.region_3d.view_distance=13
            area.spaces.active.region_3d.view_location=(0,-.5,1.8)
            area.spaces.active.region_3d.view_rotation=cam.rotation_euler.to_quaternion()
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Clinic_Street_Integrated.blend'))

def render(name,pos,target,lens=28):
    cam.data.type='PERSP';cam.data.lens=lens;cam.location=pos;aim(cam,target)
    sc.render.filepath=str(OUT/'Previews'/name)
    bpy.ops.render.render(write_still=True)

render('Clinic_Facade.png',(5.8,8,3.5),(0,0,2),36)
render('Clinic_Interior.png',(2.45,-.58,1.65),(-1.05,-2.35,1.48),20)
render('Clinic_Ceiling.png',(1.70,-.55,1.65),(-.4,-2.3,3.0),18)
# Open entrance for the connection preview only; native and exported defaults stay closed.
for ob in door.children:
    if 'Hinge_Left' in ob.name:ob.rotation_euler.z=math.radians(-100)
    if 'Hinge_Right' in ob.name:ob.rotation_euler.z=math.radians(100)
render('Clinic_Entrance_Connection.png',(1.5,-1.8,1.65),(1.5,9,1.5),25)
# Layout view is explicitly a cutaway presentation, not the saved model.
for name in ['Clinic_Ceiling','Clinic_Roof']:
    for ob in collections[name].objects:ob.hide_render=True
for ob in collections['Clinic_Walls'].objects:
    if ob.parent and ('SouthWall' in ob.parent.name or 'WestWall' in ob.parent.name):ob.hide_render=True
cam.data.type='ORTHO';cam.data.ortho_scale=9;cam.location=(-8,-11,12);aim(cam,(0,-1.6,.8))
sc.render.filepath=str(OUT/'Previews/Clinic_Layout_Cutaway.png');bpy.ops.render.render(write_still=True)
# Compact library writes above are converted to directly openable asset projects.
finalizer=BASE/'tools/finalize_clinic_integration_assets.py'
exec(compile(finalizer.read_text(encoding='utf8'),str(finalizer),'exec'))
print('CLINIC_INTEGRATION_MILESTONE1_OK',flush=True)
