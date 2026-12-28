class_name ShaveMask
extends RefCounted
## Remaining fur length per texel (255 = full coat, 0 = cut down to the short coat).
##
## Painted with a soft spherical brush in mesh-local space; exposes the result as a
## texture for the fur shader and tracks progress with a running count.

## A texel counts as shaved once its value drops below this.
const SHAVED_BELOW := 128
## Fraction of the brush radius that cuts fully; beyond it the cut fades out to the rim.
const HARD_CORE := 0.6

var texture: ImageTexture

var _map: TexelMap
var _data: PackedByteArray = []
var _countable_total := 0
var _shaved := 0
var _dirty := false


func _init(map: TexelMap) -> void:
	_map = map
	_data.resize(map.size * map.size)
	_data.fill(255)
	_countable_total = map.countable.count(1)
	texture = ImageTexture.create_from_image(to_image())


## Cuts fur inside the sphere. Returns how many countable texels became shaved.
func paint(center: Vector3, radius: float) -> int:
	var newly := 0
	for i in _map.query_sphere(center, radius):
		var distance := _map.positions[i].distance_to(center)
		var cut := int(round(smoothstep(HARD_CORE * radius, radius, distance) * 255.0))
		var texel := _map.texel_index[i]
		var old := _data[texel]
		if cut >= old:
			continue
		_data[texel] = cut
		_dirty = true
		if _map.countable[i] == 1 and old >= SHAVED_BELOW and cut < SHAVED_BELOW:
			newly += 1
	_shaved += newly
	return newly


func progress() -> float:
	if _countable_total == 0:
		return 1.0
	return float(_shaved) / float(_countable_total)


func clear_remaining() -> void:
	_data.fill(0)
	_shaved = _countable_total
	_dirty = true


## Grows the full coat back.
func reset() -> void:
	_data.fill(255)
	_shaved = 0
	_dirty = true


## Uploads pending changes to the texture. Call once per frame.
func flush() -> void:
	if not _dirty:
		return
	texture.update(to_image())
	_dirty = false


func value_at(texel: int) -> int:
	return _data[texel]


## The mask as an image, as uploaded to the texture.
func to_image() -> Image:
	return Image.create_from_data(_map.size, _map.size, false, Image.FORMAT_L8, _data)
