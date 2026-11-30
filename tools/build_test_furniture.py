import bpy, json, math, random
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'godot/assets/test_furniture'; OUT.mkdir(parents=True,exist_ok=True)
SRC=BASE/'art/blender/test_furniture'; SRC.mkdir(parents=True,exist_ok=True)
SPECS=[('TerracottaPlant','陶土盆栽',1,1,2,0,100),('ReadingStand','立式阅读架',1,1,2,.5,180),('WaitingPair','双人候诊椅',1.5,1,3,.5,250),('WaterStation','饮水台',1,1.5,2,1,350),('WaitingBench','三人候诊长椅',2,1,4,1,400),('WoodDisplay','木质展示柜',2,1,5,0,450),('PlantTrough','大型绿植花槽',2,1.5,7,0,600),('Aquarium','复古水族柜',2,2,9,0,900),('KidsReading','儿童阅读角',2,2.5,6,2,1000),('SofaSet','舒适候诊沙发组',3,2,10,1.5,1200),('HealthReading','社区健康阅读区',4,2,10,3,1600),('GreenLounge','室内绿植休息区',4,2.5,15,2,2000)]
random.seed(12)
def material(n,c):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(*c,1);m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.85;return m
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
wood=material('Old walnut',(.27,.15,.075));green=material('Ink green fabric',(.075,.19,.13));cream=material('Aged cream paint',(.72,.65,.44));terra=material('Terracotta',(.53,.23,.12));leaf=material('Leaves',(.16,.32,.11));dark=material('Soil and iron',(.055,.045,.03));paper=material('Used paper',(.83,.77,.59));water=material('Aquarium water',(.11,.39,.38))
roots=[]; records=[]; root=None

def box(n,p,s,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.name=n;o.dimensions=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);o.parent=root
 mod=o.modifiers.new('Worn edges','BEVEL');mod.width=.012;mod.segments=2;bpy.context.view_layer.objects.active=o;bpy.ops.object.modifier_apply(modifier=mod.name);return o

def pot(x,y,scale=1):
 bpy.ops.mesh.primitive_cone_add(vertices=16,radius1=.18*scale,radius2=.26*scale,depth=.42*scale,location=(x,y,.21*scale));o=bpy.context.object;o.name='Terracotta pot';o.data.materials.append(terra);o.parent=root
 box('Soil',(x,y,.41*scale),(.33*scale,.33*scale,.025),dark)
 for i in range(7):
  a=i*2.4; z=(.64+i*.06)*scale
  box('Stem',(x,y,z/2+.2*scale),(.025,.025,z-.4*scale),wood)
  bpy.ops.mesh.primitive_uv_sphere_add(segments=8,ring_count=4,radius=1,location=(x+math.cos(a)*.15*scale,y+math.sin(a)*.15*scale,z));o=bpy.context.object;o.name='Leaf';o.scale=(.26*scale,.09*scale,.065*scale);o.rotation_euler.z=a;o.data.materials.append(leaf);o.parent=root;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)

def seat(x,y,w=.55):
 box('Seat cushion',(x,y,.47),(w,.52,.14),green);box('Back cushion',(x,y+.23,.78),(w,.10,.50),green)
 for dx in [-w*.4,w*.4]:
  for dy in [-.19,.19]:box('Chair leg',(x+dx,y+dy,.21),(.065,.065,.42),wood)
 box('Back rail',(x,y+.29,.95),(w+.06,.06,.07),wood)
 o=bpy.data.objects.new('SeatAnchor_%02d'%sum(c.name.startswith('SeatAnchor') for c in root.children),None);bpy.context.collection.objects.link(o);o.parent=root;o.location=(x,y,.56);o['facing']='Godot +Z';o['purpose']='future patient seating'

def shelf(x,y,w=1.4,h=1.4):
 for dx in [-w/2,w/2]:box('Cabinet side',(x+dx,y,h/2),(.08,.38,h),wood)
 box('Cream back',(x,y+.18,h/2),(w,.06,h),cream)
 for z in [.08,h*.45,h*.85,h]:box('Shelf',(x,y,z),(w,.4,.07),wood)
 for i in range(9):box('Used book',(x-w*.42+i*w*.1,y-.05,h*.45+.19),(.065,.22,.3+(i%3)*.025),[cream,green,terra][i%3])

def table(x,y,w=.8):
 box('Table top',(x,y,.60),(w,.5,.08),wood)
 for dx in [-w*.4,w*.4]:box('Table support',(x+dx,y,.28),(.08,.38,.56),cream)
 box('Magazine',(x,y,.66),(.25,.20,.025),paper)

for id,label,w,d,deco,rep,price in SPECS:
 root=bpy.data.objects.new(id,None);bpy.context.collection.objects.link(root);roots.append(root)
 root['footprint_m']=[w,d];root['modular_unit']=True
 if id=='TerracottaPlant':pot(0,0,1.1)
 elif id=='ReadingStand':
  shelf(0,.1,.65,1.25);box('Reading ledge',(0,-.2,1.05),(.75,.35,.06),wood);box('Open pamphlet',(0,-.23,1.095),(.42,.25,.02),paper)
 elif id in ['WaitingPair','WaitingBench']:
  count=2 if id=='WaitingPair' else 3
  for i in range(count):seat((i-(count-1)/2)*.62,.16)
 elif id=='WaterStation':
  box('Water cabinet',(0,.2,.46),(.65,.6,.92),cream);box('Dispenser',(0,.2,1.12),(.48,.44,.4),cream);box('Water bottle',(0,.2,1.48),(.3,.3,.35),water);box('Tap',(0,-.08,1.13),(.12,.13,.06),dark);box('Drip tray',(0,-.13,.97),(.3,.22,.035),wood)
 elif id=='WoodDisplay':shelf(0,.15,1.7,1.65)
 elif id=='PlantTrough':
  box('Long terracotta trough',(0,0,.22),(1.8,.75,.44),terra)
  for x in [-.48,0,.48]:pot(x,0,1.1)
 elif id=='Aquarium':
  box('Cabinet',(0,0,.42),(1.6,.9,.84),wood);box('Tank water',(0,0,1.15),(1.5,.82,.56),water)
  for x in [-.79,.79]:box('Tank frame',(x,0,1.2),(.07,.95,.78),cream)
  for z in [.84,1.57]:box('Tank rim',(0,0,z),(1.65,.95,.08),wood)
  for x in [-.45,.1,.5]:box('Fish',(x,-.43,1.13+random.random()*.25),(.16,.03,.08),terra)
 elif id=='KidsReading':
  box('Woven mat',(0,0,.012),(1.9,2.35,.024),cream);shelf(0,.91,1.55,.85);seat(-.55,-.2,.43);seat(.55,-.2,.43);table(0,-.75,.7)
 elif id=='SofaSet':
  for x in [-.8,0,.8]:seat(x,.55,.76)
  for x in [-1.23,1.23]:box('Sofa arm',(x,.55,.6),(.12,.67,.5),wood)
  table(0,-.55,1.2)
 elif id=='HealthReading':
  shelf(-1.25,.65,1.2,1.5);shelf(.35,.65,1.2,1.5);seat(-1.25,-.35);seat(-.55,-.35);seat(.15,-.35);table(1.15,-.25,.7)
 elif id=='GreenLounge':
  for x in [-.9,0,.9]:seat(x,.35,.7)
  pot(-1.4,.5,1.2);pot(1.4,.5,1.2);table(0,-.65,1.3)
 # Small scuffs remain separate editable modules.
 for i in range(3):box('Wear mark',(w*.12-i*.08,.1,.025),(.035,.12,.012),wood)
 bpy.context.view_layer.update()
 points=[o.matrix_world@Vector(v) for o in root.children if o.type=='MESH' for v in o.bound_box]
 assert all(abs(p.x)<=w/2+.001 and abs(p.y)<=d/2+.001 and p.z>=-.001 for p in points),id
 bpy.ops.object.select_all(action='DESELECT');root.select_set(True)
 for o in root.children:o.select_set(True)
 bpy.context.view_layer.objects.active=root
 bpy.ops.export_scene.gltf(filepath=str(OUT/f'{id}.glb'),export_format='GLB',use_selection=True,export_extras=True)
 asset=bpy.data.scenes.new(id);asset.unit_settings.system='METRIC'
 for o in [root]+list(root.children):asset.collection.objects.link(o)
 bpy.data.libraries.write(str(SRC/f'{id}.blend'),{asset});bpy.data.scenes.remove(asset)
 records.append(dict(id=id,label=label,width=w,depth=d,area=w*d,decoration=deco,reputation=rep,price=price,seats=sum(o.name.startswith('SeatAnchor') for o in root.children)))
 root.location=((len(roots)-1)%4*4.8,(len(roots)-1)//4*3.8,0)
(OUT/'catalog.json').write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding='utf8')
scene=bpy.context.scene;scene.unit_settings.system='METRIC';scene.render.engine='CYCLES';scene.cycles.samples=24
bpy.ops.object.camera_add(location=(17,-19,22));cam=bpy.context.object;cam.rotation_euler=(Vector((7,4,0))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=22;scene.camera=cam
bpy.ops.object.light_add(type='AREA',location=(5,0,14));bpy.context.object.data.energy=3000;bpy.context.object.data.shape='DISK';bpy.context.object.data.size=14
scene.world.color=(.35,.35,.35);scene.render.resolution_x=1600;scene.render.resolution_y=1100;scene.render.resolution_percentage=100
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'Collection.blend'));scene.render.filepath=str(SRC/'Collection.png');bpy.ops.render.render(write_still=True)
print('FURNITURE_ASSETS_OK',len(records))


# Write a normal openable Blender file with the asset scene active (library files
# otherwise open an empty default scene). Also generate shop thumbnails.
exec(compile((BASE/'tools/render_furniture_thumbnails.py').read_text(encoding='utf8-sig'),str(BASE/'tools/render_furniture_thumbnails.py'),'exec'))
