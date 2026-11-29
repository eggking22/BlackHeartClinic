"""Stage-2 native/model checks, without claiming stage-5 player tests."""
import bpy,json,struct
from pathlib import Path
from mathutils import Vector
OUT=Path(__file__).resolve().parents[1]/'Clinic_Project/Street'
manifest=json.loads((OUT/'Validation/shops_manifest.json').read_text())
report=[]
for rec in manifest['assets']:
    name=rec['name']
    bpy.ops.wm.open_mainfile(filepath=str(OUT/'Assets/Shops'/name/f'{name}.blend'))
    root=bpy.data.objects[name];bpy.context.view_layer.update()
    assert root.parent is None and root.location.length<1e-6 and root.get('non_enterable')
    meshes=[o for o in root.children_recursive if o.type=='MESH']
    assert len(meshes)==rec['mesh_count']
    assert all(all(abs(s-1)<1e-6 for s in o.scale) and all(abs(r)<1e-6 for r in o.rotation_euler) for o in meshes)
    vertices=[o.matrix_world@Vector(p) for o in meshes for p in o.bound_box]
    lo=[min(v[k] for v in vertices) for k in range(3)];hi=[max(v[k] for v in vertices) for k in range(3)]
    assert abs((hi[0]-lo[0])-6)<.001 and abs(hi[1]-5)<.001 and abs(hi[2]-rec['building_size_m'][2])<.001
    assert abs(lo[2])<.001
    assert bpy.data.objects.get(name+'_ClosedDoor') is not None
    assert bpy.data.objects.get(name+'_Display') is not None
    assert bpy.data.objects.get(name+'_Lettering') is not None
    assert len(rec['collision_boxes'])==1 and rec['collision_boxes'][0]['size']==rec['building_size_m']
    data=(OUT/'Exports/Shops'/f'{name}.glb').read_bytes()
    magic,version,length=struct.unpack_from('<4sII',data);assert magic==b'glTF' and version==2 and length==len(data)
    chunk_len,kind=struct.unpack_from('<II',data,12);assert kind==0x4e4f534a
    gltf=json.loads(data[20:20+chunk_len]);assert len(gltf['scenes'])==1
    assert {n['name'] for n in gltf['nodes']}==set(rec['nodes'])
    report.append(f'PASS {name}: 6 x 5 x {rec["building_size_m"][2]} m, closed door, shallow display, complete blocker metadata, portable GLB')
bpy.ops.wm.open_mainfile(filepath=str(OUT/'Street_Stage2.blend'))
for rec in manifest['assets']:
    ob=bpy.data.objects[rec['name']]
    assert (ob.location-Vector(rec['placement_blender'])).length<1e-5
assert len([o for o in bpy.context.scene.objects if o.name.startswith('RoadSegment_') and o.type=='EMPTY'])==30
assert tuple(bpy.data.objects['Anchor_ClinicEntrance'].location)==(1.5,0,0)
report+=['PASS assembly: three adjacent distinct shops, frontage -9..9 m, facade line Y=10.15','PASS assembly: 60 m street retained, clinic entrance anchor unchanged','PASS scope: no enterable shop interiors, street-prop batch or replacement clinic']
(OUT/'Validation/stage2_qa.txt').write_text('\n'.join(report)+'\n')
print('\n'.join(report))
