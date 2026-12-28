extends Node3D
## Phase 0 prototype scene: one stand-in cat on a table, built in code.

const CAT_SCENE := preload("res://assets/models/proto_cat.glb")
const PIVOT_HEIGHT := 0.42

var pivot: Node3D
var fur_body: FurBody
var camera: Camera3D
var stroke_input: StrokeInput


func _ready() -> void:
	_build_environment()
	_build_table()
	_build_cat()
	_build_camera()
	stroke_input = StrokeInput.new()
	stroke_input.name = "StrokeInput"
	add_child(stroke_input)
	stroke_input.setup(camera, fur_body, pivot)
	add_child(preload("res://src/debug/demo_shot.gd").new())


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.95, 0.88, 0.80)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 0.92)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)


func _build_table() -> void:
	var top := CylinderMesh.new()
	top.top_radius = 0.95
	top.bottom_radius = 0.95
	top.height = 0.08
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.78, 0.80)
	material.roughness = 0.7
	top.material = material
	var table := MeshInstance3D.new()
	table.name = "Table"
	table.mesh = top
	table.position = Vector3(0, -0.04, 0)
	add_child(table)


func _build_cat() -> void:
	pivot = Node3D.new()
	pivot.name = "Pivot"
	pivot.position = Vector3(0, PIVOT_HEIGHT, 0)
	pivot.rotation_degrees = Vector3(0, -30, 0)
	add_child(pivot)

	var cat := CAT_SCENE.instantiate()
	cat.name = "Cat"
	cat.position = Vector3(0, -PIVOT_HEIGHT, 0)
	pivot.add_child(cat)

	var body: MeshInstance3D = cat.find_child("Body")
	fur_body = FurBody.new()
	fur_body.name = "FurBody"
	fur_body.mesh = body.mesh
	fur_body.transform = body.transform
	body.get_parent().add_child(fur_body)
	body.queue_free()


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 30.0
	camera.position = Vector3(0, 0.95, 3.1)
	add_child(camera)
	camera.look_at(Vector3(0, PIVOT_HEIGHT + 0.05, 0))
	camera.current = true
