"""Stage 1 only. Blender 4.5: room, portable textures, GLB, previews, QA manifest."""
import bpy, json, math, random
import numpy as np
from pathlib import Path
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'Clinic_Project'
W, D, H = 10.0, 8.0, 4.0
HX, HY = W/2, D/2
DOOR_W, DOOR_H = 2.2, 2.5
DOOR_X = HX-.35-DOOR_W/2
LEFT, RIGHT = DOOR_X-DOOR_W/2, DOOR_X+DOOR_W/2
for d in ['Assets/Room', 'Materials', 'Textures', 'Exports', 'Previews', 'Validation']:
    (OUT / d).mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'
scene.unit_settings.scale_length = 1
scene.render.engine = 'CYCLES'
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.render.resolution_x = 1400
scene.render.resolution_y = 1050
scene.render.resolution_percentage = 100
scene.world.color = (.35,.35,.35)
scene.view_settings.view_transform = 'AgX'
N=1024
y,x=np.mgrid[0:N,0:N].astype(float)/N
rng=np.random.default_rng(287)
noise=rng.random((N,N))

def texture(name, rgb):
    im=bpy.data.images.new(name, width=N, height=N)
    rgba=np.ones((N,N,4),dtype=np.float32)
    rgba[:,:,:3]=np.clip(rgb,0,1)
    im.pixels.foreach_set(rgba.ravel())
    im.filepath_raw=str(OUT/'Textures'/f'{name}.png')
    im.file_format='PNG'; im.save(); im.pack()
    return im

# Painted plaster and narrow vertical timber wainscot, with restrained wear.
green=y<1.05/H
cloud=(np.sin(x*37+y*19)+np.sin(x*71-y*31)+np.sin(x*133+y*59))/3
wall=np.zeros((N,N,3))
wall[:]=[.70,.64,.49]
wall[green]=[.25,.34,.25]
wall+=(cloud*.010+(noise-.5)*.018)[:,:,None]
seam=(np.mod(x*30,1)<.018)&green
wall[seam]*=.68
wear=(noise>.995)&green
wall[wear]=[.39,.37,.25]
wallmat_img=texture('Room_WallPaint',wall)
# 27 courses per 5.4 m texture tile; preserve plank scale when resizing.
row=np.floor(y*27).astype(int)
joint=np.mod(x*5+(row%3)*.34,1)
grain=np.sin(x*180+y*1800+np.sin(x*33)*4)
board=rng.uniform(-.045,.045,(27,6))
column=np.minimum(np.floor(x*5+(row%3)*.34).astype(int),5)
tone=board[np.minimum(row,26),column]+grain*.009+(noise-.5)*.016
wood=np.array([.40,.265,.15])[None,None,:]+tone[:,:,None]
gaps=(np.mod(y*27,1)<.023)|(joint<.007)
wood[gaps]*=.53
scratches=(np.sin(y*15470+x*6)>.999)&(np.sin(x*81+y*12)>.55)
wood[scratches]+=.065
wood_img=texture('Room_WornFloor',wood)

def mat(name,color,img=None):
    m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF'); bs.inputs['Base Color'].default_value=(*color,1)
    bs.inputs['Roughness'].default_value=.86
    if img:
        t=m.node_tree.nodes.new('ShaderNodeTexImage'); t.image=img
        m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color'])
    return m
wallmat=mat('Room_PaintedWall',(.7,.64,.49),wallmat_img)
floor=mat('Room_WornWood',(.40,.265,.15),wood_img)
trim=mat('Room_DarkWood',(.16,.105,.06))
ceilingmat=mat('Room_CeilingIvory',(.69,.66,.55))
root=bpy.data.objects.new('Room',None); scene.collection.objects.link(root)
root['interior_dimensions_m']=[W,D,H]
root['north']='Blender +Y / Godot -Z'; root['stage']=1
parts=[]; collision=[]

def box(name,loc,dims,material,uv=None,collide=False):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    ob=bpy.context.object; ob.name=name; ob.dimensions=dims
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    ob.data.materials.append(material)
    # Put object origin at its bottom center, preserving world geometry.
    for v in ob.data.vertices: v.co.z+=dims[2]/2
    ob.location.z-=dims[2]/2
    ob.parent=root
    if uv:
        layer=ob.data.uv_layers.active
        for p in ob.data.polygons:
            for li in p.loop_indices:
                v=ob.matrix_world @ ob.data.vertices[ob.data.loops[li].vertex_index].co
                # matrix updated explicitly below; derive coordinates from local geometry.
                v=ob.data.vertices[ob.data.loops[li].vertex_index].co+ob.location
                if uv=='floor': q=((v.x+HX)/5.4,(v.y+HY)/5.4)
                else: q=((v.x+v.y+6)/5.4,v.z/H)
                layer.data[li].uv=q
    parts.append(ob)
    if collide: collision.append({'name':name,'center':[loc[0],loc[2],-loc[1]],'size':[dims[0],dims[2],dims[1]]})
    return ob

box('Room_Floor',(0,0,-.075),(W,D,.15),floor,'floor',True)
box('Room_Wall_South',(0,-HY-.075,H/2),(W+.3,.15,H),wallmat,'wall',True)
box('Room_Wall_West',(-HX-.075,0,H/2),(.15,D,H),wallmat,'wall',True)
box('Room_Wall_East',(HX+.075,0,H/2),(.15,D,H),wallmat,'wall',True)
# Widened rough opening; retain 0.35 m of interior wall to its right.
box('Room_Wall_North_Left',((LEFT-HX-.15)/2,HY+.075,H/2),(LEFT+HX+.15,.15,H),wallmat,'wall',True)
box('Room_Wall_North_Right',((RIGHT+HX+.15)/2,HY+.075,H/2),(HX+.15-RIGHT,.15,H),wallmat,'wall',True)
box('Room_Wall_North_Lintel',(DOOR_X,HY+.075,(H+DOOR_H)/2),(DOOR_W,.15,H-DOOR_H),wallmat,'wall',True)
ceiling=box('Room_Ceiling',(0,0,H+.075),(W+.3,D+.3,.15),ceilingmat,collide=True)
for z,h,label in [(.055,.11,'Skirting'),(1.055,.045,'DadoRail')]:
    box(f'Room_{label}_South',(0,-HY+.012,z),(W,.024,h),trim)
    box(f'Room_{label}_West',(-HX+.012,0,z),(.024,D,h),trim)
    box(f'Room_{label}_East',(HX-.012,0,z),(.024,D,h),trim)
    box(f'Room_{label}_North_Left',((LEFT-HX)/2,HY-.012,z),(LEFT+HX,.024,h),trim)
    box(f'Room_{label}_North_Right',((RIGHT+HX)/2,HY-.012,z),(HX-RIGHT,.024,h),trim)
bpy.context.view_layer.update()
assert len(parts)==18
assert all(all(abs(v-1)<1e-6 for v in ob.scale) for ob in parts)
assert abs(bpy.data.objects['Room_Floor'].dimensions.x-W)<1e-5
assert abs(bpy.data.objects['Room_Floor'].dimensions.y-D)<1e-5
assert abs(ceiling.location.z-H)<1e-5
assert abs(RIGHT-LEFT-DOOR_W)<1e-6
assert LEFT > -HX and RIGHT < HX

# Presentation lights/cameras excluded from asset export.
def aim(ob,p): ob.rotation_euler=(Vector(p)-ob.location).to_track_quat('-Z','Y').to_euler()
def light(name,loc,energy,size,color):
    d=bpy.data.lights.new(name,'AREA'); d.energy=energy; d.shape='DISK'; d.size=size; d.color=color
    ob=bpy.data.objects.new(name,d); scene.collection.objects.link(ob); ob.location=loc; aim(ob,(0,0,0))
light('Preview_Key',(-5,-3,9),1600,7,(1,.82,.62))
light('Preview_Fill',(5,2,8),1000,6,(.78,.87,1))
bpy.ops.object.camera_add(location=(10,-14,13))
cam=bpy.context.object; cam.name='Preview_Camera'; aim(cam,(0,0,1.6)); cam.data.type='ORTHO';cam.data.ortho_scale=17.5;scene.camera=cam
bpy.ops.object.select_all(action='DESELECT')
root.select_set(True)
for ob in parts: ob.select_set(True)
bpy.context.view_layer.objects.active=root
bpy.ops.export_scene.gltf(filepath=str(OUT/'Exports/Room.glb'),export_format='GLB',use_selection=True,export_yup=True,export_extras=True)
ceiling.hide_set(True)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        area.spaces.active.region_3d.view_distance=16
        area.spaces.active.region_3d.view_location=(0,0,1)
        area.spaces.active.shading.type='MATERIAL'
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Assets/Room/Room.blend'))
if not (OUT/'Validation/furniture_manifest.json').exists():
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'Clinic_Main.blend'))
manifest={'blender':bpy.app.version_string,'interior_m':[W,D,H],'wall_thickness_m':.15,'rough_door_opening_m':[DOOR_W,DOOR_H], 'door_center_blender':[DOOR_X,HY+.075,0], 'mesh_objects':len(parts),'triangles':sum(len(o.data.polygons)*2 for o in parts),'materials':4,'collision_boxes':collision,'objects':[{'name':o.name,'dimensions':list(o.dimensions)} for o in parts]}
(OUT/'Validation/room_manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
ceiling.hide_render=True
hidden=[o for o in parts if 'South' in o.name or 'East' in o.name]
for ob in hidden: ob.hide_render=True
scene.render.filepath=str(OUT/'Previews/Room_Cutaway.png');bpy.ops.render.render(write_still=True)
for ob in hidden: ob.hide_render=False
cam.location=(0,0,14);cam.rotation_euler=(0,0,0);cam.data.ortho_scale=12.5
scene.render.filepath=str(OUT/'Previews/Room_Top.png');bpy.ops.render.render(write_still=True)
cam.data.type='PERSP';cam.data.lens=20;cam.location=(.2,-HY+.55,1.65);aim(cam,(.5,HY,1.25))
scene.render.filepath=str(OUT/'Previews/Room_Interior.png');bpy.ops.render.render(write_still=True)
print('STAGE1_ROOM_OK',json.dumps(manifest))
