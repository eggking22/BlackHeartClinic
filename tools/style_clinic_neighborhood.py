"""Reference-inspired art pass; preserves playable footprints and source assembly."""
import bpy,json,math,random
from pathlib import Path
from mathutils import Vector, Matrix
B=Path(__file__).resolve().parents[1]; O=B/'Clinic_Project/Neighborhood'
bpy.ops.wm.open_mainfile(filepath=str(O/'Clinic_Neighborhood.blend'))
s=bpy.context.scene;random.seed(73)
m=json.loads((O/'Validation/neighborhood_manifest.json').read_text())
col=bpy.data.collections.new('ReferenceStyle_Details');s.collection.children.link(col)
def mat(n,c,em=0):
 a=bpy.data.materials.new('Style_'+n);a.use_nodes=True;a.diffuse_color=(*c,1)
 p=a.node_tree.nodes['Principled BSDF'];p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=.86
 p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=em
 return a
cream=mat('RoofPlaster',(.56,.49,.38));green=mat('CanvasGreen',(.17,.32,.24));stripe=mat('CanvasCream',(.66,.59,.42));red=mat('CanvasTerracotta',(.49,.23,.14));metal=mat('TankMetal',(.29,.28,.23));wood=mat('BalconyWood',(.27,.18,.10));glass=mat('WarmWindow',(.62,.38,.12),.28)
leaf=[mat('Leaves'+str(i),c) for i,c in enumerate([(.33,.43,.09),(.43,.49,.13),(.23,.34,.10)])]
def box(root,n,p,d,a):
 mesh=bpy.data.meshes.new('StyleMesh')
 verts=[(x*d[0]/2,y*d[1]/2,z*d[2]/2) for x,y,z in [(-1,-1,-1),(-1,-1,1),(-1,1,-1),(-1,1,1),(1,-1,-1),(1,-1,1),(1,1,-1),(1,1,1)]]
 mesh.from_pydata(verts,[],[(0,4,6,2),(1,3,7,5),(0,1,5,4),(2,6,7,3),(0,2,3,1),(4,5,7,6)])
 o=bpy.data.objects.new('Style_'+n,mesh);col.objects.link(o);o.parent=root;o.location=p;mesh.materials.append(a);return o
def cyl(root,n,p,r,h,a):
 bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=r,depth=h);o=bpy.context.object;o.name='Style_'+n
 for c in list(o.users_collection):c.objects.unlink(o)
 col.objects.link(o);o.parent=root;o.location=p;o.data.materials.append(a);return o
def foliage(root,p,scale):
 bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=scale);o=bpy.context.object;o.name='Style_Foliage'
 for c in list(o.users_collection):c.objects.unlink(o)
 col.objects.link(o);o.parent=root;o.location=p;o.data.materials.append(random.choice(leaf))
def window(root,x,z):
 box(root,'WindowFrame',(x,-.045,z),(1.22,.10,1.4),wood)
 box(root,'WindowGlow',(x,-.104,z),(1.08,.018,1.24),glass)
 for dx in [-.54,0,.54]:box(root,'Mullion',(x+dx,-.13,z),(.045,.045,1.3),wood)
 box(root,'Crossbar',(x,-.13,z),(1.12,.045,.045),wood)
def roof(root,h,tank):
 box(root,'FlatRoof',(0,2.5,h+.04),(6.16,5.18,.12),cream)
 for y in [0,5]:box(root,'Parapet',(0,y,h+.21),(6.1,.13,.30),cream)
 for x in [-3,3]:box(root,'Parapet',(x,2.5,h+.21),(.13,5,.30),cream)
 if tank:
  for x in [.96,1.64]:
   for y in [3.26,3.94]:box(root,'TankLeg',(x,y,h+.35),(.07,.07,.5),metal)
  cyl(root,'WaterTank',(1.3,3.6,h+.97),.48,.85,metal)
  for z in [h+.58,h+1.32]:cyl(root,'TankBand',(1.3,3.6,z),.50,.055,wood)
  cyl(root,'TankCap',(1.3,3.6,h+1.43),.16,.12,metal)
 for i in range(3):
  x=-2.3+i*.65;y=4.1
  box(root,'RoofPlanter',(x,y,h+.22),(.4,.4,.3),red);foliage(root,(x,y,h+.52),.28)
 for i in range(6):
  box(root,'RoofWear',(random.uniform(-2.7,2.7),random.uniform(.3,4.7),h+.106),(.28,.21,.008),metal)
defs={a['name']:a for a in m['assets']};count=0
for item in m['instances']:
 if item['asset'] not in ['OchreRowHouse','ShutterWorkshop','SageResidence','BrickCourtyard']:continue
 r=bpy.data.objects[item['node']];h={'OchreRowHouse':4.15,'ShutterWorkshop':3.65,'SageResidence':4.5,'BrickCourtyard':3.25}[item['asset']]
 for ob in list(r.children):
  if ob.name.split('.')[0].endswith('_Roof'):bpy.data.objects.remove(ob,do_unlink=True)
 # Occasional upper floor and a shallow balcony add the reference's stepped silhouette.
 if count%4==1:
  wall=mat('UpperPlaster'+str(count),random.choice([(.48,.36,.24),(.35,.43,.29),(.57,.43,.32)]))
  box(r,'UpperStorey',(0,2.5,h+1.05),(6,5,2.1),wall)
  for x in [-1.9,0,1.9]:window(r,x,h+1.02)
  box(r,'BalconySlab',(0,-.38,h+.08),(5.5,.8,.12),cream)
  for x in [-2.6,-1.95,-1.3,-.65,0,.65,1.3,1.95,2.6]:box(r,'Baluster',(x,-.72,h+.51),(.035,.035,.85),wood)
  box(r,'Handrail',(0,-.72,h+.94),(5.4,.05,.05),wood)
  h+=2.1
 roof(r,h,count%2==0)
 # Canopies are above player height and never narrow the ground-level corridor.
 if count%3!=2:
  for i in range(12):
   a=(green if count%2==0 else red) if i%3 else stripe
   o=box(r,'Awning',(-2.53+i*.46,-.48,2.93),(.46,1.0,.04),a);o.rotation_euler.x=.16
   o.rotation_euler.x=0;o.data.transform(Matrix.Rotation(.16,4,'X'))
   box(r,'AwningValance',(-2.53+i*.46,-.96,2.79),(.46,.035,.19),a)
 count+=1
# Expand foliage above head level; retain original trunk/pit colliders and positions.
trees=[o for o in list(s.objects) if o.type=='EMPTY' and ('Tree_' in o.name or o.name.startswith('ExistingTree_'))]
for r in trees:
 for i in range(7):
  a=i*math.tau/7
  foliage(r,(math.cos(a)*.70,math.sin(a)*.70,3.15+(i%3)*.27),.55)
# Warmer dusk presentation in Blender; Godot retains separately authored playable lighting.
for o in s.objects:
 if o.type=='LIGHT' and o.data.type=='SUN':o.data.color=(1,.73,.45);o.data.energy=1.7
exec(compile((B/'tools/compact_neighborhood_style.py').read_text(), 'compact_style', 'exec'))
visual=[o for o in s.objects if o.type in {'MESH','EMPTY'} and not o.name.startswith('Collider_')]
bpy.ops.object.select_all(action='DESELECT')
for o in visual:o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(O/'Exports/Clinic_Neighborhood_Reference.glb'),export_format='GLB',use_selection=True,export_extras=True)
bpy.ops.wm.save_as_mainfile(filepath=str(O/'Clinic_Neighborhood_Reference.blend'))
cam=s.camera;cam.data.type='ORTHO';cam.data.ortho_scale=42;cam.location=(26,-32,31);cam.rotation_euler=(Vector((0,5,1))-cam.location).to_track_quat('-Z','Y').to_euler()
s.render.resolution_x=1440;s.render.resolution_y=1000;s.cycles.samples=24
s.render.filepath=str(O/'Previews/Styled_Overview.png');bpy.ops.render.render(write_still=True)
print('STYLE_PASS_COMPLETE',count,'facades',len(trees),'trees')
