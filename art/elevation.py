"""Render editable Overelevation icon sources: blender -b -t 2 -P art/elevation.py -- DIR."""
from pathlib import Path
import sys
from math import atan, sqrt
import bpy
from mathutils import Vector

out = Path(sys.argv[-1]).resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 8
scene.cycles.use_denoising = False
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 640
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new('Overcast')
scene.world.color = (.36, .39, .44)
scene.view_settings.view_transform = 'Standard'


def aim(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat('-Z', 'Y').to_euler()


for pos, energy, tone in [((-3, -4, 7), 720, (1, .87, .71)), ((4, 2, 4), 570, (.71, .86, 1))]:
    bpy.ops.object.light_add(type='AREA', location=pos)
    light = bpy.context.object
    light.data.energy, light.data.color, light.data.size = energy, tone, 4
    aim(light, (0, 0, 1))
bpy.ops.object.camera_add(location=(5, -8, 5))
scene.camera = camera = bpy.context.object
camera.data.type = 'ORTHO'
camera.data.ortho_scale = 4.7


def paint(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes['Principled BSDF']
    shader.inputs['Metallic'].default_value = .58
    noise = nodes.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 16
    ramp = nodes.new('ShaderNodeValToRGB')
    for key, at, color in zip(ramp.color_ramp.elements, (.33, .54), ((.073, .027, .012), rgb)):
        key.position, key.color = at, (*color, 1)
    links.new(noise.outputs['Fac'], ramp.inputs[0])
    links.new(ramp.outputs[0], shader.inputs['Base Color'])
    return mat


iron = paint('Cast iron', (.09, .12, .15))
steel = paint('Galvanised', (.54, .58, .62))
yellow = paint('Ochre', (.98, .44, .025))
rubber = paint('Tread', (.042, .035, .031))


def bar(pos, size, material, pitch=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = bpy.context.object
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.y = -atan(pitch)
    obj.data.materials.append(material)
    bevel = obj.modifiers.new('Rolled edge', 'BEVEL')
    bevel.width, bevel.segments = .024, 2
    return obj


def tower(n, step):
    for x in (-.52, .52):
        for y in (-.42, .42):
            bar((x, y, .12), (.45, .45, .24), iron)
            bar((x, y, step*n/2), (.19, .2, step*n), steel)
            bar((x, y, .27), (.29, .31, .12), yellow)
    for i in range(n):
        z = (i+1)*step
        bar((0, 0, z), (1.72, 1.26, .17), iron)
        for y in (-.53, .53):
            bar((0, y, z-.12), (1.65, .21, .22), yellow)
            bar((0, y, z-step/2), (sqrt(1.05**2+(step-.3)**2), .1, .11), steel,
                (-1)**i*(step-.3)/1.05)
            for x in (-.55, .55):
                bar((x, y*1.22, z-.12), (.13, .07, .13), steel)


def deck(z, pitch, length):
    for y in (-.5, .5):
        bar((0, y, z), (length*sqrt(1+pitch**2), .14, .23), yellow, pitch)
        for x in (-length*.44, 0, length*.44):
            bar((x, y, z+x*pitch), (.24, .19, .27), steel, pitch)
    for x in range(-5, 6):
        dx = x*length/11
        bar((dx, 0, z+dx*pitch), (length/12, .93, .12), rubber, pitch)
        if x % 3 == 0:
            bar((dx, 0, z+dx*pitch+.075), (.095, .65, .04), yellow, pitch)


icons = [('support', 0), ('ramp', 0), ('elevation-1', 1), ('elevation-2', 2), ('elevation-3', 3)]
for name, n in icons if __name__ == '__main__' else []:
    if name == 'support':
        tower(1, 1.75)
        center = .94
    elif name == 'ramp':
        deck(1, .52, 2.85)
        for y in (-.5, .5):
            bar((1.24, y, .83), (.2, .2, 1.52), steel)
            bar((0, y, .1), (2.9, .23, .2), iron)
            bar((.65, y, .59), (1.56, .12, .16), steel, -.64)
        center = .86
    else:
        tower(n, 1.02)
        for i in range(1, n+1):
            deck(i*1.02+.14, 0, 2.64)
        center = n*.51+.1
    camera.location = (-5, -8, center+3.8)
    aim(camera, (0, 0, center))
    scene.render.filepath = str(out / (name+'.png'))
    bpy.ops.wm.save_as_mainfile(filepath=str(out / (name+'.blend')))
    bpy.ops.render.render(write_still=True)
    for item in list(scene.objects):
        if item.type == 'MESH':
            bpy.data.objects.remove(item, do_unlink=True)
