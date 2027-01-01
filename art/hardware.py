"""Run blender -b -t 2 -P art/hardware.py -- DIR, then art/pack-hardware.py DIR."""
from pathlib import Path
from math import atan, pi, sqrt
import sys
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
from elevation import scene, camera, out, bar, paint, iron, steel, yellow, rubber

# Work east along local X. The camera reduces vertical height by sqrt(2).
step = 34 / 64 * sqrt(2)
blue = paint('Petrol enamel', (.042, .36, .44))
red = paint('Red lead', (.68, .075, .018))
scene.render.resolution_x = scene.render.resolution_y = 512
scene.cycles.samples = 5
camera.location = (0, -60, 60)
camera.rotation_euler = (pi/4, 0, 0)
camera.data.ortho_scale = 4
scene.world.color = (.24, .26, .30)


def rod(x, y, z, r, length, mat, pitch=0, upright=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=r, depth=length, location=(x,y,z))
    obj = bpy.context.object
    if not upright:
        obj.rotation_euler.y = pi/2 - atan(pitch)
    obj.data.materials.append(mat)
    bevel = obj.modifiers.new('Rim', 'BEVEL')
    bevel.width, bevel.segments = .012, 2


def trestle(n):
    # All heights use the same leg spacing. Stacking does not add ground pads.
    for x in (-.35,.35):
        for y in (-.29,.29):
            bar((x,y,.06),(.28,.31,.14),iron)
            bar((x,y,n*step/2),(.111,.14,n*step),steel)
            bar((x,y,.18),(.17,.18,.12),yellow)
    for i in range(n):
        z = (i+1)*step
        bar((0,-.3,z-.37),(.83,.084,.085),steel,(-1)**i*.69)
        bar((0,-.32,z-.13),(.99,.16,.13),iron)
    bar((0,0,n*step-.06),(1,.81,.1),iron)
    bar((0,-.42,n*step-.115),(1.05,.14,.16),yellow)
    for x in (-.36,.36):
        bar((x,-.51,n*step-.11),(.123,.08,.11),steel)


def frame(sign):
    slope = sign * step / 3
    for y in (-.408,.408):
        bar((0,y,-.1),(3*sqrt(1+slope*slope),.09,.16),iron,slope)
        for x in (-1.24,0,1.24):
            bar((x,y,x*slope-.15),(.135,.16,.24),yellow,slope)
        bar((sign*1.25,y,-.05),(.12,.12,.648),steel)
        bar((0,y,-step/2), (2.65,.115,.098),iron)
        bar((sign*.66,y,-.16),(1.29,.076,.085),steel,sign*.36)


def belt(sign, y=0):
    length = 3 if sign else 1
    slope = sign*step/3
    bar((0,y,0),(length*sqrt(1+slope*slope)+.02,.86,.12),rubber,slope)
    for j in range(length):
        x = j - length//2
        for k in range(-2,3):
            u = x+k*.2
            bar((u,y,u*slope+.058),(.176,.72,.034),iron,slope)
        for side in (-1,1):
            b = y+side*.407
            bar((x,b,x*slope+.04),(1.04,.094,.149),steel,slope)
            bar((x-.19,b,(x-.19)*slope+.06),(.46,.104,.15),yellow,slope)
            bar((x+.28,b,(x+.28)*slope+.06),(.109,.13,.17),iron,slope)
            # Paired swept cleats cast into the tread to show travel at rest.
            cleat = bar((x,y+side*.146,x*slope+.093),(.115,.388,.043),yellow,slope)
            cleat.rotation_euler.z = side*.55


def drive():
    for y in (-.5,.5):
        belt(0,y)
        rod(0,y,.192,.265,.23,iron,upright=True)
        for i in range(6):
            bar((0,y,.29),(.589,.066,.087),steel).rotation_euler.z = i*pi/6
        rod(0,y,.332,.19,.09,rubber,upright=True)
        rod(0,y,.38,.102,.083,yellow,upright=True)
    bar((-.04,0,.276),(.32,.68,.18),iron)
    for y in (-.92,.92):
        bar((0,y,.17),(.73,.132,.284),red)
    for y,mat in [(-.12,red),(.12,blue)]:
        rod(0,y,.43,.075,.19,mat,upright=True)


def conduit(sign):
    length = 3 if sign else 1
    slope = sign*step/3
    rod(0,0,0,.221,length*sqrt(1+slope*slope)+.04,steel,slope)
    for j in range(length):
        x = j-length//2
        for dx,r,w,mat in [(-.27,.262,.245,iron),(-.28,.275,.093,blue),(-.14,.258,.04,steel)]:
            rod(x+dx,0,(x+dx)*slope,r,w,mat,slope)
        bar((x+.175,0,(x+.175)*slope+.212),(.32,.096,.035),blue,slope)


def hub():
    for z,r,h,mat in [(0,.376,.27,iron),(.14,.37,.09,steel),(.215,.29,.12,blue),(.287,.17,.08,iron)]:
        rod(0,0,z,r,h,mat,upright=True)
    bar((0,0,.34),(.25,.07,.045),steel)


def render(name, build, fixed=False):
    build()
    root = bpy.data.objects.new('Map projection',None)
    scene.collection.objects.link(root)
    root.scale.y = sqrt(2)
    facing = bpy.data.objects.new(name,None)
    scene.collection.objects.link(facing)
    facing.parent = root
    if name == 'tower-3':
        facing.location.z = -sqrt(2)/2  # restored by the prototype shift
    for obj in list(scene.objects):
        if obj.type == 'MESH':
            obj.parent = facing
    bpy.ops.wm.save_as_mainfile(filepath=str(out / (name+'.blend')))
    for d in ([4] if fixed else [0,4,8,12]):
        facing.rotation_euler.z = (4-d)*pi/8
        scene.render.filepath = str(out / f'{name}-{d}.png')
        bpy.ops.render.render(write_still=True)
    for obj in list(scene.objects):
        if obj.type in ('MESH','EMPTY'):
            bpy.data.objects.remove(obj,do_unlink=True)


for n in (1,2,3):
    render(f'tower-{n}',lambda:trestle(n),True)
render('hub',hub,True)
render('shoe',lambda:bar((0,0,0),(.38,.21,.16),steel),True)
render('splitter',drive)
render('socket',lambda:rod(.31,0,0,.215,.425,steel))
for suffix,sign in [('',0),('-up',1),('-down',-1)]:
    if sign:
        render('frame'+suffix,lambda:frame(sign))
    render('belt'+suffix,lambda:belt(sign))
    render('pipe'+suffix,lambda:conduit(sign))
