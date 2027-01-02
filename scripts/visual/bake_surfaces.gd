extends SceneTree
## Offline baker for every texture the visual upgrade uses. Nothing is downloaded: all maps come from noise and maths.
##   godot --resolution 64x64 --position -9000,-9000 --path . -s res://scripts/visual/bake_surfaces.gd
## Needs a real renderer: with --headless the dummy renderer drops the pixels and saves empty textures.
## Output: assets/visual/surfaces.res (Texture2DArray, one layer per surface) and assets/visual/cloud_noise.res (3D noise).
## Channels: R,G = tangent-space normal xy, B = roughness, A = tone (0.5 is neutral; multiplies the tint).

const N := 512
const NAMES := ["paint", "concrete", "roofcoat", "metal", "corrugated", "brick", "wood", "rock", "fabric", "foliage", "tile",
	"plastic"]
const BUMP := [1.2, 2.2, 2.6, 0.9, 7.0, 5.0, 3.2, 6.0, 2.6, 6.0, 4.0, 0.4]

var _n := {}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/visual")
	_n.big = _noise(1, 0.008, 4)
	_n.mid = _noise(2, 0.03, 4)
	_n.fine = _noise(3, 0.16, 2)
	_n.cell = _noise(4, 0.05, 1, true)
	_n.crack = _noise(5, 0.014, 1, true, FastNoiseLite.RETURN_DISTANCE2_SUB)
	var layers: Array[Image] = []
	for i in NAMES.size():
		layers.append(_layer(i))
	var arr := Texture2DArray.new()
	arr.create_from_images(layers)
	print("surfaces: ", error_string(ResourceSaver.save(arr, "res://assets/visual/surfaces.res", ResourceSaver.FLAG_COMPRESS)))
	_clouds()
	quit()

func _noise(s: int, freq: float, oct: int, cell := false, ret := FastNoiseLite.RETURN_DISTANCE) -> PackedByteArray:
	var f := FastNoiseLite.new()
	f.seed = s
	f.frequency = freq
	f.fractal_octaves = oct
	f.noise_type = FastNoiseLite.TYPE_CELLULAR if cell else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	if cell:
		f.fractal_type = FastNoiseLite.FRACTAL_NONE
		f.cellular_return_type = ret
	var im := f.get_seamless_image(N, N, false, false, 0.25)
	im.convert(Image.FORMAT_L8)
	return im.get_data()

func _layer(k: int) -> Image:
	var h := PackedFloat32Array()
	h.resize(N * N)
	var ro := h.duplicate()
	var tone := h.duplicate()
	for y in N:
		for x in N:
			var i := y * N + x
			var b: float = _n.big[i] / 255.0
			var m: float = _n.mid[i] / 255.0
			var f: float = _n.fine[i] / 255.0
			var c: float = _n.cell[i] / 255.0
			var cr: float = _n.crack[i] / 255.0
			var H := 0.5
			var R := 0.6
			var T := 0.5
			match k:
				0:  # paint: scuffs and chips
					var chip := smoothstep(0.66, 0.72, m)
					H = 0.5 - chip * 0.35 + f * 0.06
					R = 0.48 + b * 0.2 + chip * 0.3
					T = 0.5 + (b - 0.5) * 0.22 - chip * 0.10
				1:  # concrete: pores, stains, form lines every half tile
					var pore := smoothstep(0.30, 0.18, c)
					var ln := _line(y, N / 2, 3)
					H = 0.5 - pore * 0.4 - ln * 0.5 + f * 0.12
					R = 0.86 - b * 0.16
					T = 0.5 + (b - 0.5) * 0.45 + (m - 0.5) * 0.16 - pore * 0.05 - ln * 0.16
				2:  # roof coat: elastomeric paint, roller passes, overlapping seams, worn patches down to concrete
					var roll := sin(x / float(N) * TAU * 14.0 + (m - 0.5) * 4.0) * 0.5 + 0.5
					var seam := _line(y, N / 2, 4)
					var worn := smoothstep(0.56, 0.74, b * 0.85 + m * 0.15)
					H = 0.5 + roll * 0.05 + f * 0.10 + seam * 0.45 - worn * 0.12
					R = 0.50 + worn * 0.35 + (m - 0.5) * 0.25
					T = 0.5 + (b - 0.5) * 0.35 + (roll - 0.5) * 0.05 + seam * 0.08 - worn * 0.1
				3:  # metal: brushed, scratched
					var br: float = _n.fine[(y * N + (x >> 5)) % (N * N)] / 255.0
					H = 0.5 + (br - 0.5) * 0.25
					R = 0.34 + br * 0.14 + b * 0.18
					T = 0.5 + (br - 0.5) * 0.12 + (b - 0.5) * 0.2
				4:  # corrugated sheet with rust runs
					H = sin(x / float(N) * TAU * 12.0) * 0.5 + 0.5
					var rust := smoothstep(0.55, 0.75, b)
					R = 0.46 + rust * 0.4
					T = 0.5 + (H - 0.5) * 0.14 - rust * 0.2 + (f - 0.5) * 0.05
				5:  # brick / block courses
					var row := y / (N / 8)
					var bx := (x + (row % 2) * (N / 8)) % N
					var j := maxf(_line(y, N / 8, 5), _line(bx, N / 4, 5))
					var id := fposmod(sin(float(row * 13 + (bx / (N / 4)) * 7)) * 43758.5, 1.0)
					H = 0.7 - j * 0.6 + f * 0.14
					R = 0.84 + j * 0.1
					T = 0.5 + (id - 0.5) * 0.26 + (m - 0.5) * 0.14 - j * 0.14
				6:  # planks
					var p := x / (N / 6)
					var g: float = _n.mid[((y >> 3) * N + (x * 3) % N + p * 97) % (N * N)] / 255.0
					var gap := _line(x, N / 6, 4)
					var pid := fposmod(sin(p * 91.7) * 43758.5, 1.0)
					H = 0.6 + (g - 0.5) * 0.3 - gap * 0.6
					R = 0.72 + g * 0.16
					T = 0.5 + (pid - 0.5) * 0.24 + (g - 0.5) * 0.3 - gap * 0.3
				7:  # rock and soil
					var ck := smoothstep(0.10, 0.02, cr)
					H = m * 0.6 + f * 0.2 + b * 0.3 - ck * 0.3
					R = 0.92
					T = 0.5 + (m - 0.5) * 0.5 + (b - 0.5) * 0.3 - ck * 0.16
				8:  # woven cloth
					var wv := sin(x / float(N) * TAU * 64.0) * sin(y / float(N) * TAU * 64.0) * 0.5 + 0.5
					H = wv * 0.5 + f * 0.1 + b * 0.5
					R = 0.9
					T = 0.5 + (b - 0.5) * 0.24 + (wv - 0.5) * 0.10
				9:  # foliage clumps
					H = 1.0 - c
					R = 0.78
					T = 0.5 + (0.5 - c) * 0.7 + (f - 0.5) * 0.2 + (b - 0.5) * 0.2
				10:  # floor tiles
					var tj := maxf(_line(x, N / 4, 4), _line(y, N / 4, 4))
					var tid := fposmod(sin(float((x / (N / 4)) * 17 + (y / (N / 4)) * 5)) * 43758.5, 1.0)
					H = 0.6 - tj * 0.5
					R = 0.28 + (b - 0.3) * 0.3 + tj * 0.5
					T = 0.5 + (tid - 0.5) * 0.12 + (m - 0.5) * 0.08 - tj * 0.2
				11:  # moulded plastic
					H = 0.5 + f * 0.05
					R = 0.34 + b * 0.1
					T = 0.5 + (b - 0.5) * 0.08
			h[i] = H
			ro[i] = R
			tone[i] = T
	var out := PackedByteArray()
	out.resize(N * N * 4)
	for y in N:
		for x in N:
			var i := y * N + x
			var dx := h[y * N + (x + 1) % N] - h[y * N + (x + N - 1) % N]
			var dy := h[((y + 1) % N) * N + x] - h[((y + N - 1) % N) * N + x]
			var nn := Vector3(-dx * BUMP[k], -dy * BUMP[k], 1.0).normalized()
			out[i * 4] = int((nn.x * 0.5 + 0.5) * 255.0)
			out[i * 4 + 1] = int((nn.y * 0.5 + 0.5) * 255.0)
			out[i * 4 + 2] = int(clampf(ro[i], 0.05, 1.0) * 255.0)
			out[i * 4 + 3] = int(clampf(tone[i], 0.0, 1.0) * 255.0)
	var im := Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, out)
	im.generate_mipmaps()
	return im

func _line(v: int, period: int, w: int) -> float:
	var d := v % period
	d = mini(d, period - d)
	return clampf(1.0 - d / float(w), 0.0, 1.0)

func _clouds() -> void:
	# R = billowy base (inverted cellular eroded by simplex), G = fine billows. 64 cubed, tileable.
	var s := 64
	var w := FastNoiseLite.new()
	w.noise_type = FastNoiseLite.TYPE_CELLULAR
	w.frequency = 0.055
	w.fractal_octaves = 3
	w.fractal_type = FastNoiseLite.FRACTAL_FBM
	w.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var p := FastNoiseLite.new()
	p.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	p.frequency = 0.03
	p.fractal_octaves = 3
	var d: FastNoiseLite = w.duplicate()
	d.frequency = 0.13
	d.fractal_octaves = 2
	var a := w.get_seamless_image_3d(s, s, s, true, 0.25)
	var b := p.get_seamless_image_3d(s, s, s, false, 0.25)
	var c := d.get_seamless_image_3d(s, s, s, true, 0.25)
	var im: Array[Image] = []
	for z in s:
		for q: Image in [a[z], b[z], c[z]]:
			q.convert(Image.FORMAT_L8)
		var A: PackedByteArray = a[z].get_data()
		var B: PackedByteArray = b[z].get_data()
		var C: PackedByteArray = c[z].get_data()
		var o := PackedByteArray()
		o.resize(s * s * 2)
		for i in s * s:
			o[i * 2] = clampi(int(A[i] * 0.62 + B[i] * 0.38), 0, 255)
			o[i * 2 + 1] = C[i]
		im.append(Image.create_from_data(s, s, false, Image.FORMAT_RG8, o))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_RG8, s, s, s, false, im)
	print("clouds: ", error_string(ResourceSaver.save(t, "res://assets/visual/cloud_noise.res", ResourceSaver.FLAG_COMPRESS)))
