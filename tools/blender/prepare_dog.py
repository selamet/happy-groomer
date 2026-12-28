"""Prepares an AI-generated dog model for the grooming game.

Run from the project root:
    /Applications/Blender.app/Contents/MacOS/Blender --background --python tools/blender/prepare_dog.py -- \
        assets/source/tripo/poodle_v25.glb assets/models/poodle.glb

The source model is expected to stand on four legs. The output has one mesh object named
Body: about one unit long, nose toward +X (Blender axes, +Z up), feet on the ground,
original UVs and coat texture kept, and the fur length factor stored in the red channel
of a vertex colour attribute (1 = full coat).
"""

import os
import sys

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector

TARGET_LENGTH = 1.0
FACE_RADIUS = 0.2  # around the muzzle, in body lengths
FACE_MIN_FACTOR = 0.04
PAW_HEIGHT = 0.07
PAW_MIN_FACTOR = 0.35


def arguments():
    args = sys.argv[sys.argv.index("--") + 1:]
    return os.path.abspath(args[0]), os.path.abspath(args[1])


def import_body(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    body = max(meshes, key=lambda o: len(o.data.vertices))
    for other in meshes:
        if other is not body:
            bpy.data.objects.remove(other)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    body.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    body.name = "Body"
    body.data.name = "Body"
    return body


def keep_largest_piece(body):
    """Deletes stray geometry: everything not connected to the largest piece.

    Vertices that share a position count as one, because UV seams split them.
    """
    mesh = body.data
    parent = list(range(len(mesh.vertices)))

    def root(index):
        while parent[index] != index:
            parent[index] = parent[parent[index]]
            index = parent[index]
        return index

    welded = {}
    for vertex in mesh.vertices:
        key = tuple(round(c * 10000.0) for c in vertex.co)
        parent[vertex.index] = welded.setdefault(key, vertex.index)
    for edge in mesh.edges:
        a, b = root(edge.vertices[0]), root(edge.vertices[1])
        if a != b:
            parent[b] = a
    sizes = {}
    for index in range(len(parent)):
        sizes[root(index)] = sizes.get(root(index), 0) + 1
    largest = max(sizes, key=sizes.get)
    stray = [index for index in range(len(parent)) if root(index) != largest]
    work = bmesh.new()
    work.from_mesh(mesh)
    work.verts.ensure_lookup_table()
    bmesh.ops.delete(work, geom=[work.verts[index] for index in stray], context="VERTS")
    work.to_mesh(mesh)
    work.free()
    mesh.update()
    return len(sizes) - 1


def fill_untextured_patches():
    """Paints the grey patches the generator left untextured with the average coat colour.

    Dark texels (eyes, nose, shadows) are kept; only light, colourless ones are replaced.
    """
    filled = 0
    for image in bpy.data.images:
        if image.size[0] == 0:
            continue
        pixels = numpy.array(image.pixels[:], dtype=numpy.float32).reshape(-1, 4)
        rgb = pixels[:, :3]
        high = rgb.max(axis=1)
        saturation = (high - rgb.min(axis=1)) / numpy.maximum(high, 1e-5)
        coat = saturation > 0.3
        grey = (saturation < 0.16) & (high > 0.3)
        if not coat.any() or not grey.any():
            continue
        rgb[grey] = rgb[coat].mean(axis=0)
        image.pixels.foreach_set(pixels.ravel())
        image.pack()
        filled += int(grey.sum())
    return filled


def bounds(body):
    xs, ys, zs = zip(*[tuple(v.co) for v in body.data.vertices])
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def normalise(body):
    """Longest horizontal axis becomes X, the head (the tallest end) faces +X, feet at z = 0."""
    low, high = bounds(body)
    size = high - low
    if size.y > size.x:
        body.data.transform(Matrix.Rotation(1.5707963, 4, "Z"))
        low, high = bounds(body)
    top = [v.co for v in body.data.vertices if v.co.z > high.z - 0.12 * (high.z - low.z)]
    centre_x = (low.x + high.x) / 2.0
    if sum(c.x for c in top) / len(top) < centre_x:
        body.data.transform(Matrix.Rotation(3.14159265, 4, "Z"))
        low, high = bounds(body)
    scale = TARGET_LENGTH / (high.x - low.x)
    offset = Vector((-(low.x + high.x) / 2.0, -(low.y + high.y) / 2.0, -low.z))
    body.data.transform(Matrix.Scale(scale, 4) @ Matrix.Translation(offset))
    body.data.update()


def muzzle_point(body):
    """The front-most point of the head: the muzzle tip."""
    _, high = bounds(body)
    front = [v.co for v in body.data.vertices if v.co.x > high.x - 0.04]
    return sum(front, Vector()) / len(front)


def paint_fur_length(body):
    muzzle = muzzle_point(body)
    attribute = body.data.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for loop in body.data.loops:
        position = body.data.vertices[loop.vertex_index].co
        factor = 1.0
        distance = (position - muzzle).length
        if distance < FACE_RADIUS:
            blend = distance / FACE_RADIUS
            factor = min(factor, FACE_MIN_FACTOR + (1.0 - FACE_MIN_FACTOR) * blend * blend)
        if position.z < PAW_HEIGHT:
            factor = min(factor, PAW_MIN_FACTOR + (1.0 - PAW_MIN_FACTOR) * position.z / PAW_HEIGHT)
        attribute.data[loop.index].color = (factor, factor, factor, 1.0)
    body.data.color_attributes.active_color = attribute
    body.data.color_attributes.render_color_index = 0
    return muzzle


def main():
    source, output = arguments()
    body = import_body(source)
    stray_pieces = keep_largest_piece(body)
    filled = fill_untextured_patches()
    normalise(body)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_smooth()
    muzzle = paint_fur_length(body)

    os.makedirs(os.path.dirname(output), exist_ok=True)
    options = dict(filepath=output, export_format="GLB", export_apply=True, export_yup=True)
    try:
        bpy.ops.export_scene.gltf(export_vertex_color="ACTIVE", export_all_vertex_colors=False, **options)
    except TypeError:
        bpy.ops.export_scene.gltf(**options)
    low, high = bounds(body)
    print("PREPARED stray_pieces_removed=%d grey_texels_filled=%d triangles=%d size=%.3f,%.3f,%.3f muzzle=%.3f,%.3f,%.3f -> %s" % (
        stray_pieces, filled, len(body.data.polygons), high.x - low.x, high.y - low.y, high.z - low.z,
        muzzle.x, muzzle.y, muzzle.z, output))


main()
