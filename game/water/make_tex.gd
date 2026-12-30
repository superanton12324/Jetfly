extends SceneTree
## Makes tex/foam.res. Every channel is spread evenly over 0..1, so "value > 1 - cover" covers that share of the area.
## r foam lace, g soft noise, b caustic web (not spread), a fine bubbles. Run: tools/gd script water/make_tex.gd
const N := 512

func _noise(kind: int, freq: float, oct: int, sd: int, warp: float) -> PackedFloat32Array:
	var f := FastNoiseLite.new()
	f.seed = sd
	f.noise_type = FastNoiseLite.TYPE_CELLULAR if kind == 3 else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	f.frequency = freq
	f.fractal_type = FastNoiseLite.FRACTAL_FBM if oct > 1 else FastNoiseLite.FRACTAL_NONE
	f.fractal_octaves = oct
	f.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	f.domain_warp_enabled = warp > 0.0
	f.domain_warp_amplitude = warp
	f.domain_warp_frequency = 0.02
	var b := f.get_seamless_image(N, N, false, false, 0.2, true).get_data()
	var o := PackedFloat32Array(); o.resize(N * N)
	for i in N * N: o[i] = b[i] / 255.0
	return o

func _even(a: PackedFloat32Array) -> PackedFloat32Array:
	var h := PackedInt32Array(); h.resize(4096)
	var lo := 1e9; var hi := -1e9
	for v in a: lo = minf(lo, v); hi = maxf(hi, v)
	var idx := PackedInt32Array(); idx.resize(a.size())
	for i in a.size():
		idx[i] = int((a[i] - lo) / (hi - lo) * 4095.0); h[idx[i]] += 1
	for i in range(1, 4096): h[i] += h[i - 1]
	for i in a.size(): a[i] = float(h[idx[i]]) / a.size()
	return a

func _init() -> void:
	var a := _noise(3, 0.026, 1, 11, 22.0); var b := _noise(3, 0.062, 1, 12, 12.0); var c := _noise(3, 0.14, 1, 13, 6.0)
	var s := _noise(1, 0.012, 5, 14, 0.0); var s2 := _noise(1, 0.03, 4, 16, 0.0)
	var web := _noise(3, 0.022, 1, 15, 22.0)
	var lace := PackedFloat32Array(); lace.resize(N * N); var fine := lace.duplicate()
	for i in N * N:
		lace[i] = -minf(a[i] * 0.8, b[i] * 0.7 + 0.08) - 0.12 * c[i] + (s2[i] - 0.5) * 0.45
		fine[i] = -c[i] + (s2[i] - 0.5) * 0.3
	lace = _even(lace); fine = _even(fine); s = _even(s)
	var o := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for i in N * N: o.set_pixel(i % N, i / N, Color(lace[i], s[i], pow(1.0 - web[i], 5.0), fine[i]))
	o.generate_mipmaps()
	print(ResourceSaver.save(ImageTexture.create_from_image(o), "res://water/tex/foam.res", ResourceSaver.FLAG_COMPRESS))
	for y in N:
		for x in N: var v := lace[y * N + x]; o.set_pixel(x, y, Color(v, v, v) if x < 256 else Color.WHITE * smoothstep(0.55, 0.85, v))
	o.save_png("res://shots/water_foamtex.png")
	quit()
