extends Node
## The world maps on the CPU and as global shader textures. x = east, z = south, y = up.
const SIZE := 32768.0
const HALF := SIZE * 0.5
const NO_WATER := -1000.0

var height_res := 0
var _h := PackedFloat32Array()
var water_res := 0
var _w := PackedFloat32Array()
var biome_a: Image
var biome_b: Image
var aux: Image
var land_a: Image     # roads and streams, see LAND in BRIEF.md
var land_b: Image     # settlement, moisture, flow, keep clear
var land := {}        # land.json: roads, streams, towns, lots
var layout := {}
var _keep := []      # keeps textures alive
var textures := {}  # the same textures by global name, e.g. textures["g_height"]

func _enter_tree() -> void:
	var dir := "res://world/maps/"
	layout = JSON.parse_string(FileAccess.get_file_as_string(dir + "layout.json"))
	height_res = int(layout.height_res)
	water_res = int(layout.water_res)
	var hb := FileAccess.get_file_as_bytes(dir + "height.bin")
	var wb := FileAccess.get_file_as_bytes(dir + "water.bin")
	_h = hb.to_float32_array()
	_w = wb.to_float32_array()
	var r := int(layout.biome_res)
	biome_a = Image.create_from_data(r, r, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(dir + "biome_a.bin"))
	biome_b = Image.create_from_data(r, r, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(dir + "biome_b.bin"))
	aux = Image.create_from_data(r, r, false, Image.FORMAT_RGBA8, FileAccess.get_file_as_bytes(dir + "aux.bin"))
	_global("g_height", Image.create_from_data(height_res, height_res, false, Image.FORMAT_RF, hb))
	_global("g_water", Image.create_from_data(water_res, water_res, false, Image.FORMAT_RF, wb))
	_global("g_biome_a", biome_a)
	_global("g_biome_b", biome_b)
	_global("g_aux", aux)
	# Mip chain of maximum heights: lets rays skip empty air. Built offline.
	var mb := FileAccess.get_file_as_bytes(dir + "height_max.bin")
	var mr := int(layout.max_res)
	_global("g_height_max", Image.create_from_data(mr, mr, true, Image.FORMAT_RF, mb))
	# Roads, streams and settlements. Without the files the textures say "nothing here".
	land_a = _land(dir + "land_a.bin", Color(1, 0, 1, 0))
	land_b = _land(dir + "land_b.bin", Color(0, 0.5, 0, 0))
	_global("g_land_a", land_a)
	_global("g_land_b", land_b)
	if FileAccess.file_exists(dir + "land.json"):
		land = JSON.parse_string(FileAccess.get_file_as_string(dir + "land.json"))
	RenderingServer.global_shader_parameter_set("g_world_size", SIZE)
	# Empty 3D texture until sky sets the real one, so early shaders bind the right type.
	var fog := ImageTexture3D.new()
	fog.create(Image.FORMAT_RGBAH, 1, 1, 1, false, [Image.create(1, 1, false, Image.FORMAT_RGBAH)])
	_keep.append(fog)
	RenderingServer.global_shader_parameter_set("g_veil_far", fog)

func _land(path: String, empty: Color) -> Image:
	if FileAccess.file_exists(path):
		var b := FileAccess.get_file_as_bytes(path)
		var n := int(sqrt(b.size() / 4.0))
		if n * n * 4 == b.size():
			return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, b)
	var i := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	i.fill(empty)
	return i

func _global(n: String, img: Image) -> void:
	var t := ImageTexture.create_from_image(img)
	_keep.append(t)
	textures[n] = t
	RenderingServer.global_shader_parameter_set(n, t)

func _process(_d: float) -> void:
	RenderingServer.global_shader_parameter_set("g_time", fmod(Time.get_ticks_msec() / 1000.0, 3600.0))

func _bilinear(a: PackedFloat32Array, n: int, x: float, z: float) -> float:
	var u := clampf((x + HALF) / SIZE * n - 0.5, 0.0, n - 1.001)
	var v := clampf((z + HALF) / SIZE * n - 0.5, 0.0, n - 1.001)
	var i := int(u); var j := int(v)
	var fx := u - i; var fz := v - j
	var k := j * n + i
	return lerpf(lerpf(a[k], a[k + 1], fx), lerpf(a[k + n], a[k + n + 1], fx), fz)

## Ground height, including the sea floor.
func height_at(x: float, z: float) -> float:
	return _bilinear(_h, height_res, x, z)

func normal_at(x: float, z: float, e := 8.0) -> Vector3:
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

## Water surface height, or NO_WATER where there is none.
func water_level_at(x: float, z: float) -> float:
	var i := clampi(int((x + HALF) / SIZE * water_res), 0, water_res - 1)
	var j := clampi(int((z + HALF) / SIZE * water_res), 0, water_res - 1)
	var l := _w[j * water_res + i]
	return l if l > height_at(x, z) else NO_WATER

## Highest of ground and water: what the jet would hit.
func surface_at(x: float, z: float) -> float:
	return maxf(height_at(x, z), water_level_at(x, z))

## Set by the water module: height of the sea waves at a point.
var sea_wave := Callable()

## Height of the waves above the calm sea; 0 on land, lakes and rivers.
func wave_at(x: float, z: float) -> float:
	if not sea_wave.is_valid() or absf(water_level_at(x, z)) > 0.01: return 0.0
	return sea_wave.call(x, z)

## Like surface_at, with the tops of the waves.
func wave_surface_at(x: float, z: float) -> float:
	return surface_at(x, z) + maxf(wave_at(x, z), 0.0)

## Weights: grass, alpine, desert, canyon, coast, fjord, volcanic, autumn.
func biome_at(x: float, z: float) -> PackedFloat32Array:
	var n := biome_a.get_width()
	var i := clampi(int((x + HALF) / SIZE * n), 0, n - 1)
	var j := clampi(int((z + HALF) / SIZE * n), 0, n - 1)
	var a := biome_a.get_pixel(i, j); var b := biome_b.get_pixel(i, j)
	return PackedFloat32Array([a.r, a.g, a.b, a.a, b.r, b.g, b.b, b.a])
