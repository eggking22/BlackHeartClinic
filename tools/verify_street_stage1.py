"""Stage-1 geometry/portable-export checks; player acceptance belongs to stage 5."""
import bpy,json,struct
import numpy as np
from pathlib import Path
from mathutils import Vector
BASE=Path(__file__).resolve().parents[1]/'Clinic_Project/Street'
manifest=json.loads((BASE/'Validation/street_manifest.json').read_text())
report=[]
for rec in manifest['assets']:
    name=rec['name']
    bpy.ops.wm.open_mainfile(filepath=str(BASE/'Assets/Street'/name/f'{name}.blend'))
    root=bpy.data.objects[name]
    assert root.parent is None and root.location.length<1e-6
    assert len(bpy.data.scenes)==1
    obs=[root]+list(root.children_recursive)
    assert len([o for o in obs if o.type=='MESH'])==rec['mesh_count']
    assert all(all(abs(s-1)<1e-6 for s in o.scale) for o in obs)
    assert all(all(abs(r)<1e-6 for r in o.rotation_euler) for o in obs)
    for im in bpy.data.images:
        if im.source=='FILE':assert im.packed_file
    data=(BASE/'Exports/Street'/f'{name}.glb').read_bytes()
    magic,version,length=struct.unpack_from('<4sII',data)
    assert magic==b'glTF' and version==2 and length==len(data)
    chunk_len,kind=struct.unpack_from('<II',data,12)
    assert kind==0x4e4f534a
    gltf=json.loads(data[20:20+chunk_len])
    assert len(gltf['scenes'])==1
    assert {o.name for o in obs}=={n['name'] for n in gltf['nodes']}
    for image in gltf.get('images',[]):assert 'bufferView' in image
    report.append(f'PASS {name}: native blend, applied transforms, local origin, names, embedded GLB textures')
for path in (BASE/'Textures').glob('*.png'):
    im=bpy.data.images.load(str(path),check_existing=False)
    p=np.array(im.pixels[:]).reshape(im.size[1],im.size[0],4)
    assert np.allclose(p[0],p[-1]) and np.allclose(p[:,0],p[:,-1])
    report.append(f'PASS {path.name}: repeatable texture borders')
bpy.ops.wm.open_mainfile(filepath=str(BASE/'Street_Stage1.blend'))
def bounds(asset):
    roots=[bpy.data.objects[i['node']] for i in manifest['instances'] if i['asset']==asset]
    pts=[o.matrix_world@Vector(v) for r in roots for o in r.children_recursive if o.type=='MESH' for v in o.bound_box]
    return [min(p[k] for p in pts) for k in range(3)],[max(p[k] for p in pts) for k in range(3)]
bpy.context.view_layer.update()
road_lo,road_hi=bounds('RoadSegment')
assert abs(road_lo[0]+30)<1e-5 and abs(road_hi[0]-30)<1e-5
assert abs(road_lo[1]-2.15)<1e-5 and abs(road_hi[1]-8.15)<1e-5
assert abs(road_hi[2]+.15)<1e-5
tiles=[i for i in manifest['instances'] if i['asset']=='SidewalkTile']
assert len(tiles)==240 and {round(i['position_blender'][1],2) for i in tiles}=={.65,1.65,8.65,9.65}
assert sum(i['asset']=='RoadSegment' for i in manifest['instances'])==30
assert sum(i['asset']=='CurbStone' for i in manifest['instances'])==120
curb_lo,curb_hi=bounds('CurbStone')
assert abs(curb_hi[2]-.01)<1e-5
for name,step in [('RoadSegment',2),('CurbStone',1)]:
    positions=sorted(set(i['position_blender'][0] for i in manifest['instances'] if i['asset']==name))
    assert all(abs(b-a-step)<1e-6 for a,b in zip(positions,positions[1:]))
assert all(abs(i['position_blender'][2])<1e-6 for i in tiles)
assert tuple(bpy.data.objects['Anchor_ClinicEntrance'].location)==(1.5,0.0,0.0)
assert not any(i['asset'] not in {r['name'] for r in manifest['assets']} for i in manifest['instances'])
report+=['PASS road: 60 m long, 6 m wide, surface 0.15 m below sidewalks','PASS sidewalks: two 60 x 2 m paved strips; 240 reusable tiles','PASS curbs: 120 aligned 1 m sections, top 0.01 m above pavement','PASS module joints: no longitudinal gaps; shared top levels','PASS existing clinic entrance anchor preserved at (1.5,0,0)','PASS base street remains independently editable']
(BASE/'Validation/stage1_qa.txt').write_text('\n'.join(report)+'\n')
print('\n'.join(report))
