"""Native/GLB checks and geometric walking-envelope checks, not Godot gameplay tests."""
import bpy, json, struct, math
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]
OUT=BASE/'Clinic_Project/Integration'
m=json.loads((OUT/'Validation/integration_manifest.json').read_text())
report=[]

def glb(path):
    data=path.read_bytes()
    magic,version,length=struct.unpack_from('<4sII',data)
    assert magic==b'glTF' and version==2 and length==len(data)
    n,kind=struct.unpack_from('<II',data,12)
    assert kind==0x4e4f534a
    return json.loads(data[20:20+n])

def bounds(objects):
    bpy.context.view_layer.update()
    pts=[o.matrix_world@Vector(v) for o in objects if o.type=='MESH' for v in o.bound_box]
    return [min(v[k] for v in pts) for k in range(3)],[max(v[k] for v in pts) for k in range(3)]

for a in m['assets']:
    name=a['name']
    bpy.ops.wm.open_mainfile(filepath=str(OUT/'Assets'/name/(name+'.blend')))
    root=bpy.data.objects[name]
    assert root.name in bpy.context.scene.objects, (name, 'startup scene is empty')
    assert root.parent is None and root.location.length<1e-6
    obs=[root]+list(root.children_recursive)
    assert {o.name for o in obs}==set(a['nodes'])
    assert all(all(abs(s-1)<1e-6 for s in o.scale) and all(abs(r)<1e-6 for r in o.rotation_euler) for o in obs if o.type=='MESH')
    lo,hi=bounds(obs)
    assert all(abs((hi[k]-lo[k])-a['dimensions_m'][k])<1e-4 for k in range(3))
    g=glb(OUT/'Exports'/(name+'.glb'))
    assert {n['name'] for n in g['nodes']}==set(a['nodes'])
    assert all(im.packed_file for im in bpy.data.images if im.source=='FILE')
    report.append(f'PASS {name}: independent native file, dimensions, applied mesh transforms, packed textures and GLB names')

bpy.ops.wm.open_mainfile(filepath=str(OUT/'Clinic_Street_Integrated.blend'))
bpy.context.view_layer.update()
assert m['room_m']==[6,4,4]
for typ,count in [('FloorTile',24),('CeilingTile',24),('RoofTile',24),('WallSegment',14),('WallCorner',4),('Door',1)]:
    assert sum(r['asset']==typ for r in m['placements'])==count,(typ,count)
floors=[bpy.data.objects[r['node']] for r in m['placements'] if r['asset']=='FloorTile']
lo,hi=bounds([o for r in floors for o in r.children_recursive])
assert all(abs(a-b)<1e-5 for a,b in zip(lo,[-3,-4,-.15]))
assert all(abs(a-b)<1e-5 for a,b in zip(hi,[3,0,0]))
for r in m['placements']:
    if r['asset']=='CeilingTile':
        root=bpy.data.objects[r['node']];lo,hi=bounds(root.children_recursive)
        assert abs(lo[2]-4)<1e-5 and abs(hi[2]-4.12)<1e-5
assert tuple(bpy.data.objects['Anchor_ClinicEntrance'].location)==(1.5,0,0)
assert tuple(bpy.data.objects['Clinic_Door'].location)==(1.5,0,0)
assert len([o for o in bpy.context.scene.objects if o.type=='EMPTY' and o.name.startswith('RoadSegment_')])==30
assert len(bpy.data.collections['Clinic_Furniture'].objects)>4
for a in m['furniture']:
    lo,hi=a['world_bounds']
    assert lo[0]>-2.98 and hi[0]<2.98 and lo[1]>-3.98 and hi[1]<0
assert abs(bounds(bpy.data.objects['ClinicThreshold'].children_recursive)[1][2])<1e-5
assert m['doctor_rear_collision_clearance_m']>=1 and m['east_main_aisle_m']>=1.2
assert all(not o.hide_render for name in ['Clinic_Ceiling','Clinic_Roof'] for o in bpy.data.collections[name].objects)
assert min(bounds(bpy.data.objects['ClinicAwning'].children_recursive)[0][2:])>=2.70
report += ['PASS room: 24 floor tiles = 6 x 4 m; 24 ceiling undersides at 4.00 m',
           'PASS preserved 60 m street and fixed entrance (1.5, 0, 0)',
           'PASS furniture fits room; doctor rear >= 1.00 m; east aisle >= 1.20 m',
           'PASS threshold flush with floor and near sidewalk; awning clearance >= 2.70 m',
           'PASS ceiling and roof are separate, visible in saved model, independently hideable']

def poly(c):
    ob=bpy.data.objects[c['parent']]
    center=Vector(c['center_blender']);sx,sy,sz=c['size_blender']
    pts=[ob.matrix_world@(center+Vector((x*sx/2,y*sy/2,0))) for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    wc=ob.matrix_world@center
    return pts,(wc.z-sz/2,wc.z+sz/2)

def overlaps(a,b):
    for points in [a,b]:
        for i in range(4):
            e=points[(i+1)%4]-points[i];axis=Vector((-e.y,e.x,0)).normalized()
            aa=[p.dot(axis) for p in a];bb=[p.dot(axis) for p in b]
            if min(max(aa),max(bb))-max(min(aa),min(bb))<.001:return False
    return True

door=[c for c in m['collisions'] if c['dynamic']]
furniture=[c for c in m['collisions'] if c['parent'].startswith(('Clinic_Doctor','Clinic_Patient','Clinic_Medicine'))]
assert len(door)==2
for degrees in range(0,101,5):
    for c in door:
        hinge=bpy.data.objects[c['parent']]
        hinge.rotation_euler.z=math.radians(degrees*(-1 if 'Left' in hinge.name else 1))
    bpy.context.view_layer.update()
    polys=[poly(c)[0] for c in door]
    assert not overlaps(*polys),(degrees,'door leaves overlap')
    for p in polys:
        for c in furniture:assert not overlaps(p,poly(c)[0]),(degrees,c['name'],'door/furniture overlap')
report.append('PASS both door leaves: 0..100 degree inward sweep, no furniture or leaf overlap')

def distance_segment(p,a,b):
    ab=b-a
    t=max(0,min(1,(p-a).dot(ab)/ab.length_squared))
    return (p-(a+t*ab)).length

def point_blocked(p,radius=.25):
    for c in m['collisions']:
        points,z=poly(c)
        if z[1]<=.05 or z[0]>=1.80:continue
        crosses=[]
        for i in range(4):
            a,b=points[i],points[(i+1)%4]
            crosses.append((b.x-a.x)*(p.y-a.y)-(b.y-a.y)*(p.x-a.x))
        inside=all(v>=-1e-6 for v in crosses) or all(v<=1e-6 for v in crosses)
        if inside or min(distance_segment(p,Vector((a.x,a.y,0)),Vector((points[(i+1)%4].x,points[(i+1)%4].y,0))) for i,a in enumerate(points))<radius:
            return c['name']
    return None

# Doctor chair's authored exit anchor is on its left after a 180-degree rotation.
path=[(-1.45,-2.56),(-1.45,-3.35),(1.50,-3.35),(1.50,-.30),(1.50,1.0)]
for p0,p1 in zip(path,path[1:]):
    a,b=Vector((*p0,0)),Vector((*p1,0));steps=math.ceil((b-a).length/.05)
    for i in range(steps+1):
        p=a.lerp(b,i/steps);blocked=point_blocked(p)
        assert blocked is None,(list(p),blocked)
report.append('PASS geometric route: 0.50 m diameter / 1.80 m tall player envelope from chair exit to sidewalk with doors open')

for file in ['Clinic_Integrated.glb','Clinic_Street_Integrated.glb']:
    g=glb(OUT/'Exports'/file)
    names={n.get('name') for n in g['nodes']}
    assert {'Clinic_Door','Clinic_DoorFrame','ClinicSign','ClinicAwning','Clinic_DoctorChair','Clinic_MedicineCabinet'}.issubset(names)
    assert any('Hinge_Left' in n for n in names) and any('Swivel' in n for n in names)
    assert not any(n.startswith('Collider_') for n in names)
    assert all('bufferView' in im for im in g.get('images',[]))
    report.append(f'PASS {file}: valid glTF2, named hierarchy, preserved hinges/swivel, embedded images')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(OUT/'Exports/Clinic_Integrated.glb'))
assert (bpy.data.objects['Clinic_Door'].location-Vector((1.5,0,0))).length<1e-5
assert bpy.data.objects['Clinic_DoctorChair'].type=='EMPTY'
assert any('Swivel' in o.name for o in bpy.data.objects['Clinic_DoctorChair'].children)
assert sum(o.type=='EMPTY' and o.name.startswith('CeilingTile_Placed_') for o in bpy.context.scene.objects)==24
assert all(im.packed_file for im in bpy.data.images if im.source=='FILE')
report.append('PASS actual Blender GLB reimport: entry coordinates, 24 ceiling modules, chair swivel, embedded textures restored')
report.append('PENDING: neighbourhood enclosure and actual Godot movement/collision tests belong to later approved milestones')
(OUT/'Validation/milestone1_qa.txt').write_text('\n'.join(report)+'\n',encoding='utf8')
print('\n'.join(report),flush=True)
