"""Saved geometry, no-void sightline sampling, source preservation, native/GLB QA."""
import bpy,json,math,struct,hashlib,sys
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project/Neighborhood'
m=json.loads((OUT/'Validation/neighborhood_manifest.json').read_text())
report=[]
assert hashlib.sha256(Path(m['source']).read_bytes()).hexdigest()==m['source_sha256']
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Clinic_Neighborhood.blend'))
bpy.context.view_layer.update()
for name,old in m['original_object_transforms'].items():
    assert name in bpy.data.objects, name
    now=list(sum((list(row) for row in bpy.data.objects[name].matrix_world),[]))
    assert max(abs(a-b) for a,b in zip(now,old))<1e-5,(name,'moved original object')
assert tuple(bpy.data.objects['Clinic_Door'].location)==(1.5,0,0)
assert sum(o.type=='EMPTY' and o.name.startswith('RoadSegment_') for o in bpy.context.scene.objects)==30
for shop in ['GroceryStoreFacade','RestaurantFacade','BarberShopFacade']:assert bpy.data.objects[shop]['non_enterable']
report.append('PASS original integration file SHA256 unchanged; all original mesh/root transforms preserved')
report.append('PASS existing 60 m street, fixed clinic doorway, furniture and three original shops preserved')

# Non-enterable background mass must not intrude into near sidewalk's continuous 1.30 m strip.
for item in m['instances']:
    root=bpy.data.objects[item['node']]
    assert root.get('background_only') or item['asset']=='ExistingTree'
    if item['collection']=='Background_ReplaceOnExpansion':
        assert root.get('replace_on_expansion') and len(root['occupied_plot_bounds_blender'])==4
    if item['asset'] not in ['OchreRowHouse','SageResidence','ShutterWorkshop','BrickCourtyard','DistantRoofHouse']:continue
    assert root.get('non_enterable')
    boxes=json.loads(root['collision_boxes_json'])
    for c in boxes:
        center=Vector(c['center']);s=Vector(c['size'])
        pts=[root.matrix_world@(center+Vector((x*s.x/2,y*s.y/2,0))) for x in [-1,1] for y in [-1,1]]
        lo=[min(p[k] for p in pts) for k in range(2)];hi=[max(p[k] for p in pts) for k in range(2)]
        assert hi[0]<=-30 or lo[0]>=30 or hi[1]<=.15+1e-5 or lo[1]>=1.45-1e-5,(root.name,'walk corridor overlap')
        if lo[1]<0 and hi[1]>-100 and lo[0]<50 and hi[0]>-50:
            assert root.get('replace_on_expansion'),(root.name,'permanent mass overlaps future expansion land')
report.append('PASS new building colliders clear the near sidewalk; southern plot metadata permits future replacement')

# Build a world-space opaque triangle tree; do not count sky/clouds or alpha glazing as enclosure.
verts=[];faces=[]
for ob in bpy.context.scene.objects:
    if ob.type!='MESH' or ob.hide_render or ob.name.startswith('SkyCloudCluster'):continue
    data=ob.data;data.calc_loop_triangles();start=len(verts)
    verts.extend([ob.matrix_world@v.co for v in data.vertices])
    for tri in data.loop_triangles:
        mat=data.materials[tri.material_index] if len(data.materials)>tri.material_index else None
        if mat and mat.use_nodes:
            bs=mat.node_tree.nodes.get('Principled BSDF')
            if bs and bs.inputs['Alpha'].default_value<.9:continue
        faces.append(tuple(start+i for i in tri.vertices))
tree=BVHTree.FromPolygons(verts,faces,all_triangles=True)
samples=0;farthest=0;misses=[]
for x in [-29.5,-24,-18,-12,-6,1.5,6,12,18,24,29.5]:
    for y in [.55,1.15]:
        for z in [1.30,1.65,1.80]:
            origin=Vector((x,y,z))
            for pitch in [0,-10,-35,-75]:
                p=math.radians(pitch)
                for deg in range(0,360,5):
                    a=math.radians(deg);direction=Vector((math.cos(a)*math.cos(p),math.sin(a)*math.cos(p),math.sin(p)))
                    location,normal,idx,distance=tree.ray_cast(origin,direction,150)
                    samples+=1
                    if location is None:misses.append({'origin':list(origin),'heading':deg,'pitch':pitch})
                    else:farthest=max(farthest,distance)
(OUT/'Validation/sightline_samples.json').write_text(json.dumps({'samples':samples,'misses':misses,'maximum_hit_distance_m':farthest,
    'method':'Opaque geometry rays from 22 sidewalk positions at 3 eye heights; 72 headings x 4 level/downward pitches. Upward sky is intentional. Not a substitute for runtime walkthrough.'},indent=2),encoding='utf8')
assert not misses,('uncovered sightlines',len(misses),misses[:5])
report.append(f'PASS {samples} opaque geometry rays: no level/downward void from sampled sidewalk eye positions; farthest hit {farthest:.2f} m')
assert m['scene_triangles']<250000,m['scene_triangles']
report.append(f'PASS scene geometry budget: {m["scene_triangles"]} placed triangles (<250,000), shared meshes retained')

def glb(path):
    data=path.read_bytes();magic,ver,length=struct.unpack_from('<4sII',data)
    assert magic==b'glTF' and ver==2 and length==len(data)
    length,kind=struct.unpack_from('<II',data,12);assert kind==0x4e4f534a
    return json.loads(data[20:20+length])
for file in ['Clinic_Neighborhood.glb','Neighborhood_Background.glb']:
    g=glb(OUT/'Exports'/file);names={n.get('name') for n in g['nodes']}
    assert all(item['node'] in names for item in m['instances'])
    assert all('bufferView' in im for im in g.get('images',[]))
    assert not any(n.startswith('Collider_') for n in names)
    report.append(f'PASS {file}: named asset roots, valid glTF 2, embedded textures')

if '--geometry-only' in sys.argv:
    (OUT/'Validation/geometry_qa.txt').write_text('\n'.join(report)+'\n',encoding='utf8')
    print('\n'.join(report),flush=True)
    raise SystemExit(0)
for rec in m['assets']:
    name=rec['name'];bpy.ops.wm.open_mainfile(filepath=str(OUT/'Assets'/name/(name+'.blend')))
    root=bpy.data.objects[name]
    assert name in bpy.context.scene.objects and root.location.length<1e-6
    obs=[root]+list(root.children_recursive)
    assert {o.name for o in obs}==set(rec['nodes'])
    assert all(all(abs(v-1)<1e-6 for v in ob.scale) and all(abs(v)<1e-6 for v in ob.rotation_euler) for ob in obs if ob.type=='MESH')
    assert {n['name'] for n in glb(OUT/'Exports'/(name+'.glb'))['nodes']}==set(rec['nodes'])
    assert all(im.packed_file for im in bpy.data.images if im.source=='FILE')
    report.append('PASS independent native asset and GLB: '+name)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT/'Exports/Clinic_Neighborhood.glb'))
assert (bpy.data.objects['Clinic_Door'].location-Vector((1.5,0,0))).length<1e-5
assert bpy.data.objects['East_StreetTurn'].location.x==30 and bpy.data.objects['West_StreetTurn'].location.x==-30
assert all(bpy.data.objects[i['node']].get('replace_on_expansion') for i in m['instances'] if i['replace_on_expansion'])
report.append('PASS real GLB reimport: entry, street turns and replace-on-expansion extras restored')
report.append('PENDING milestone 3: actual Godot collision/player boundaries/lighting; upper sky is intentionally open')
(OUT/'Validation/milestone2_qa.txt').write_text('\n'.join(report)+'\n',encoding='utf8')
print('\n'.join(report),flush=True)
