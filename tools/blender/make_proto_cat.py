"""Generates the stand-in cat used by the Phase 0 prototype.

Run from the project root:
    /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/make_proto_cat.py

Output: assets/models/proto_cat.glb with objects Body, Eye_L, Eye_R, Nose.
Blender axes: +X is the cat's nose, +Z is up. The glTF exporter converts to Y up.
The Body's vertex colour (red channel) is the fur length factor: 1 = full coat.
"""

import math
import os

import bpy
from mathutils import Vector

OUTPUT = os.path.join(os.getcwd(), "assets", "models", "proto_cat.glb")
VOXEL_SIZE = 0.022
TARGET_TRIANGLES = 3400

# Points that keep the coat short around them: (position, radius, factor at the centre).
SHORT_FUR_ZONES = [
    (Vector((0.50, 0.0, 0.63)), 0.20, 0.18),  # face
    (Vector((0.38, 0.12, 0.84)), 0.10, 0.30),  # ears
    (Vector((0.38, -0.12, 0.84)), 0.10, 0.30),
]
PAW_HEIGHT = 0.12  # fur shortens toward the paws below this height


def add_ellipsoid(location, scale, rotation=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.scale = scale
    return obj


def add_cone(location, radius, depth, rotation):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=radius, radius2=radius * 0.15, depth=depth, location=location, rotation=rotation)
    return bpy.context.active_object


def build_parts():
    parts = [
        add_ellipsoid((0.0, 0.0, 0.40), (0.36, 0.23, 0.23)),  # body
        add_ellipsoid((0.20, 0.0, 0.44), (0.20, 0.21, 0.22)),  # chest
        add_ellipsoid((0.36, 0.0, 0.64), (0.20, 0.20, 0.18)),  # head
        add_ellipsoid((0.52, 0.0, 0.59), (0.075, 0.10, 0.065)),  # muzzle
        add_cone((0.36, 0.12, 0.84), 0.075, 0.16, (math.radians(-14), 0.0, 0.0)),  # ears
        add_cone((0.36, -0.12, 0.84), 0.075, 0.16, (math.radians(14), 0.0, 0.0)),
    ]
    for x in (0.22, -0.22):
        for y in (0.12, -0.12):
            parts.append(add_ellipsoid((x, y, 0.17), (0.07, 0.07, 0.17)))  # legs
            parts.append(add_ellipsoid((x + 0.02, y, 0.035), (0.085, 0.075, 0.035)))  # paws
    # Tail: a chain of spheres sweeping up and back.
    for i in range(9):
        t = i / 8.0
        angle = math.radians(20 + 80 * t)
        position = (-0.33 - 0.30 * math.sin(angle) * t - 0.03 * t, 0.0, 0.46 + 0.42 * t)
        radius = 0.055 - 0.012 * t
        parts.append(add_ellipsoid(position, (radius, radius, radius)))
    return parts


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def fuse_and_simplify(obj):
    """Voxel-remesh the overlapping parts into one skin, smooth the joins, reduce triangles."""
    remesh = obj.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = VOXEL_SIZE
    bpy.ops.object.modifier_apply(modifier=remesh.name)

    smooth = obj.modifiers.new("Smooth", "SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 12
    bpy.ops.object.modifier_apply(modifier=smooth.name)

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")

    triangles = len(obj.data.polygons)
    decimate = obj.modifiers.new("Decimate", "DECIMATE")
    decimate.ratio = min(1.0, TARGET_TRIANGLES / triangles)
    bpy.ops.object.modifier_apply(modifier=decimate.name)

    # Put the feet on the ground plane.
    lowest = min(v.co.z for v in obj.data.vertices)
    for v in obj.data.vertices:
        v.co.z -= lowest
    bpy.ops.object.shade_smooth()
    return lowest


def unwrap(obj):
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def fur_factor(position):
    factor = 1.0
    for center, radius, minimum in SHORT_FUR_ZONES:
        distance = (position - center).length
        if distance < radius:
            blend = distance / radius
            factor = min(factor, minimum + (1.0 - minimum) * blend * blend)
    if position.z < PAW_HEIGHT:
        factor = min(factor, 0.35 + 0.65 * (position.z / PAW_HEIGHT))
    return factor


def paint_fur_length(obj, z_offset):
    """Stores the fur length factor in the red channel of a vertex colour attribute."""
    attribute = obj.data.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for loop in obj.data.loops:
        position = obj.data.vertices[loop.vertex_index].co + Vector((0.0, 0.0, z_offset))
        f = fur_factor(position)
        attribute.data[loop.index].color = (f, f, f, 1.0)
    obj.data.color_attributes.active_color = attribute
    obj.data.color_attributes.render_color_index = 0


def add_detail(name, location, radius, color):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, radius=radius, location=location)
    obj = bpy.context.active_object
    obj.name = name
    bpy.ops.object.shade_smooth()
    material = bpy.data.materials.new(name + "Material")
    material.diffuse_color = color
    material.use_nodes = True
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.25
    obj.data.materials.append(material)
    return obj


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = join(build_parts(), "Body")
    lowest = fuse_and_simplify(body)
    unwrap(body)
    paint_fur_length(body, lowest)

    dark = (0.03, 0.03, 0.04, 1.0)
    add_detail("Eye_L", (0.535, 0.085, 0.67 - lowest), 0.034, dark)
    add_detail("Eye_R", (0.535, -0.085, 0.67 - lowest), 0.034, dark)
    add_detail("Nose", (0.60, 0.0, 0.605 - lowest), 0.024, (0.85, 0.45, 0.50, 1.0))

    os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
    options = dict(filepath=OUTPUT, export_format="GLB", export_apply=True, export_yup=True)
    try:
        bpy.ops.export_scene.gltf(export_vertex_color="ACTIVE", export_all_vertex_colors=False, **options)
    except TypeError:
        bpy.ops.export_scene.gltf(**options)

    size = [max(v.co[i] for v in body.data.vertices) - min(v.co[i] for v in body.data.vertices) for i in range(3)]
    print("PROTO_CAT triangles=%d size=%.3f,%.3f,%.3f -> %s" % (len(body.data.polygons), size[0], size[1], size[2], OUTPUT))


main()
