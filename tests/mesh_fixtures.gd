class_name MeshFixtures
extends RefCounted
## Tiny meshes for tests.


## A unit quad on the XZ plane. UVs map x -> u and z -> v, scaled by uv_scale.
static func quad(normal: Vector3, uv_scale: float = 1.0) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var corners := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)])
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for c in corners:
		uvs.append(Vector2(c.x, c.z) * uv_scale)
		normals.append(normal)
	arrays[Mesh.ARRAY_VERTEX] = corners
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
