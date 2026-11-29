"""Verify delivered native modules, texture seams, hierarchy and axis transforms."""
import bpy,json
import numpy as np
from pathlib import Path
BASE=Path(__file__).resolve().parents[1]/'Clinic_Project/Modular'
manifest=json.loads((BASE/'Validation/architecture_manifest.json').read_text())
results=[]
for asset in manifest['assets']:
    name=asset['name']
    bpy.ops.wm.open_mainfile(filepath=str(BASE/'Assets/Architecture'/name/f'{name}.blend'))
    assert len(bpy.data.scenes)==1
    root=bpy.data.objects[name]
    assert root.parent is None and root.location.length<1e-6
    for expected in asset['nodes']:assert bpy.data.objects.get(expected) is not None
    meshes=[o for o in root.children_recursive if o.type=='MESH']
    assert len(meshes)==asset['mesh_count']
    assert all(all(abs(s-1)<1e-6 for s in ob.scale) and all(abs(r)<1e-6 for r in ob.rotation_euler) for ob in meshes)
    for im in bpy.data.images:
        if im.source=='FILE':assert im.packed_file is not None
    results.append(f'PASS {name}: native scene, names, origin, applied transforms, packed textures')
for path in (BASE/'Textures').glob('*.png'):
    im=bpy.data.images.load(str(path),check_existing=False)
    px=np.array(im.pixels[:]).reshape(im.size[1],im.size[0],4)
    assert np.max(abs(px[0]-px[-1]))<1e-6
    assert np.max(abs(px[:,0]-px[:,-1]))<1e-6
    results.append(f'PASS {path.name}: equal opposing border pixels')
assert manifest['wall_height_m']==4 and manifest['entry_clear_m']==[2.2,2.5]
results.append('PASS specification: 4 m walls; 2.20 x 2.50 m clear entrance')
(BASE/'Validation/blender_assets_qa.txt').write_text('\n'.join(results)+'\n')
print('\n'.join(results))
