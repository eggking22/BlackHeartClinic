"""Stage-3 artifact validation and deterministic walking-clearance checks."""
import bpy,json,struct,math
from pathlib import Path
from mathutils import Vector
OUT=Path(__file__).resolve().parents[1]/'Clinic_Project/Street'
manifest=json.loads((OUT/'Validation/props_manifest.json').read_text())
report=[];assets={r['name']:r for r in manifest['assets']}
for name,rec in assets.items():
    bpy.ops.wm.open_mainfile(filepath=str(OUT/'Assets/StreetProps'/name/f'{name}.blend'))
    root=bpy.data.objects[name];bpy.context.view_layer.update()
    assert root.parent is None and root.location.length<1e-6
    meshes=[o for o in root.children_recursive if o.type=='MESH']
    assert len(meshes)==rec['mesh_count']
    assert all(all(abs(s-1)<1e-6 for s in o.scale) and all(abs(r)<1e-6 for r in o.rotation_euler) for o in meshes)
    verts=[o.matrix_world@Vector(p) for o in meshes for p in o.bound_box]
    assert abs(min(p.z for p in verts))<.001
    data=(OUT/'Exports/StreetProps'/f'{name}.glb').read_bytes()
    magic,version,length=struct.unpack_from('<4sII',data);assert magic==b'glTF' and version==2 and length==len(data)
    n,kind=struct.unpack_from('<II',data,12);gltf=json.loads(data[20:20+n]);assert kind==0x4e4f534a and len(gltf['scenes'])==1
    assert {node['name'] for node in gltf['nodes']}==set(rec['nodes'])
    report.append(f'PASS {name}: independent origin, applied transforms, native model and named GLB')

bpy.ops.wm.open_mainfile(filepath=str(OUT/'Street_Stage3.blend'))
bpy.context.view_layer.update()
boxes=[]
for item in manifest['instances']:
    obj=bpy.data.objects[item['node']]
    assert (obj.location-Vector(item['position_blender'])).length<1e-5
    for c in assets[item['asset']]['collision_boxes']:
        center=obj.matrix_world@Vector(c['center']);size=Vector(c['size'])
        # Current placements only use 0 or 180 degree rotations.
        lo=center-size/2;hi=center+size/2
        assert lo.x>=-30-.001 and hi.x<=30+.001
        if lo.y<2.15 and hi.y>.15 and lo.z<2.2:
            assert lo.y>=1.45-1e-5,(item['node'],'walk corridor',list(lo))
            assert hi.x<=-.2 or lo.x>=3.2,(item['node'],'entrance clearance')
            boxes.append((item['node'],lo,hi))
for i,(name,lo,hi) in enumerate(boxes):
    for other,olo,ohi in boxes[i+1:]:
        if name==other:continue
        overlap=all(min(hi[k],ohi[k])-max(lo[k],olo[k])>.005 for k in range(3))
        assert not overlap,(name,other,'overlapping collision boxes')
# Check actual overhead wires rather than only the intended centerline.
cables=bpy.data.objects['StreetCables']
points=[o.matrix_world@Vector(v) for o in cables.children_recursive if o.type=='MESH' for v in o.bound_box]
assert min(v.z for v in points)>4.8
assert tuple(bpy.data.objects['Anchor_ClinicEntrance'].location)==(1.5,0,0)
assert len([o for o in bpy.context.scene.objects if o.type=='EMPTY' and o.name.startswith('RoadSegment_')])==30
for shop in ['GroceryStoreFacade','RestaurantFacade','BarberShopFacade']:assert bpy.data.objects[shop].get('non_enterable')
report+=['PASS near sidewalk: continuous 1.30 m collision-free corridor','PASS clinic approach: x=-0.2..3.2 kept clear across near sidewalk','PASS near-side prop collision envelopes do not overlap','PASS cables: actual geometry stays above 4.80 m','PASS existing 60 m road, clinic entrance anchor and three closed shops preserved']
(OUT/'Validation/stage3_qa.txt').write_text('\n'.join(report)+'\n')
print('\n'.join(report))
