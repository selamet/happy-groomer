class_name FurBody
extends Node3D
## An animal body covered in shell fur that can be shaved.
##
## Builds the shell stack, the shave mask and a collision body for the given mesh.

const FUR_SHADER := preload("res://src/grooming/fur_shell.gdshader")
const BODY_COLLISION_LAYER := 1

@export var mesh: ArrayMesh
## The animal's coat texture; tints the fur and shows where the coat is cut.
@export var albedo_texture: Texture2D
@export var shell_count := 16
@export var fur_length := 0.065
## 0 = straight coat, 1 = tight curls.
@export var curl := 0.0
@export var short_length := 0.006
@export var fur_color := Color(1.0, 0.98, 0.96)
@export var tip_color := Color(1.0, 1.0, 1.0)
@export var mask_size := 256
## How far the touch surface sits outside the skin, so touching the fur itself registers.
@export var collision_inflate := 0.04

var mask: ShaveMask

var _material: ShaderMaterial


func _ready() -> void:
	mask = ShaveMask.new(TexelMap.bake(mesh, mask_size))
	_material = ShaderMaterial.new()
	_material.shader = FUR_SHADER
	_material.set_shader_parameter("mask_tex", mask.texture)
	if albedo_texture != null:
		_material.set_shader_parameter("albedo_tex", albedo_texture)
	_material.set_shader_parameter("curl", curl)
	_material.set_shader_parameter("fur_length", fur_length)
	_material.set_shader_parameter("short_ratio", short_length / fur_length)
	_material.set_shader_parameter("fur_color", fur_color)
	_material.set_shader_parameter("tip_color", tip_color)
	for i in shell_count + 1:
		var shell := MeshInstance3D.new()
		shell.name = "Skin" if i == 0 else "Shell%d" % i
		shell.mesh = mesh
		shell.material_override = _material
		shell.set_instance_shader_parameter("shell_t", float(i) / float(shell_count))
		shell.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		add_child(shell)
	add_child(_build_touch_body())


## Shaves fur around a point given in world space. Returns newly shaved texel count.
func shave_at(world_position: Vector3, world_radius: float) -> int:
	return mask.paint(to_local(world_position), world_radius)


## Converts a hit on the touch surface to the matching point on the skin.
func skin_point(hit_position: Vector3, hit_normal: Vector3) -> Vector3:
	return hit_position - hit_normal * collision_inflate


func _process(_delta: float) -> void:
	mask.flush()


func _build_touch_body() -> StaticBody3D:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		var v := indices[i]
		faces[i] = verts[v] + normals[v] * collision_inflate
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.name = "TouchBody"
	body.collision_layer = BODY_COLLISION_LAYER
	body.collision_mask = 0
	body.add_child(collider)
	return body
