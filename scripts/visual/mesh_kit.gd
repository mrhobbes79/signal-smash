class_name MeshKit
extends RefCounted
## Procedural geometry. Builds merged, chamfered low-poly meshes. COLOR.rgb = tint, COLOR.a = 1 - edge wear,
## UV2.x = surface layer, UV2.y = metallic (or sway weight on cloth). Normals are smooth on purpose: outlines need
## connected shells, and the shaders rebuild flat facets from derivatives.

enum { PAINT, CONCRETE, ROOF, METAL, CORRUGATED, BRICK, WOOD, ROCK, FABRIC, FOLIAGE, TILE, PLASTIC }

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _i := PackedInt32Array()
var tint := Color.WHITE
var layer := 0
var metal := 0.0

func _tri(p: Array[Vector3], nn: Array[Vector3], col: Color, center: Vector3) -> void:
	# Godot front faces are clockwise: flip when the winding would face the shape's centre
	var flip := (p[1] - p[0]).cross(p[2] - p[0]).dot((p[0] + p[1] + p[2]) / 3.0 - center) > 0.0
	var b := _v.size()
	for k in 3:
		_v.append(p[k])
		_n.append(nn[k])
		_c.append(col)
		_u.append(Vector2(layer, metal))
	_i.append_array([b, b + 2, b + 1] if flip else [b, b + 1, b + 2])

func _quad(p: Array[Vector3], nn: Array[Vector3], col: Color, center: Vector3) -> void:
	_tri([p[0], p[1], p[2]], [nn[0], nn[1], nn[2]], col, center)
	_tri([p[0], p[2], p[3]], [nn[0], nn[2], nn[3]], col, center)

func box(size: Vector3, xf := Transform3D(), chamfer := -1.0, taper := 1.0) -> MeshKit:
	var h := size / 2.0
	var c := chamfer if chamfer >= 0.0 else clampf(minf(size.x, minf(size.y, size.z)) * 0.16, 0.0, 0.06)
	var wear := Color(tint, 0.0)
	var flat := Color(tint, 1.0)
	var o := xf.origin
	var pt := func(s: Vector3, a: int) -> Vector3:
		var q := Vector3(s.x * h.x, s.y * h.y, s.z * h.z)
		for k in 3:
			if k != a:
				q[k] -= s[k] * c
		if s.y > 0.0:
			q.x *= taper
			q.z *= taper
		return xf * q
	var nm := func(s: Vector3) -> Vector3: return (xf.basis * s).normalized()
	for a in 3:
		var u := (a + 1) % 3
		var w := (a + 2) % 3
		for sg: float in [-1.0, 1.0]:
			var p: Array[Vector3] = []
			var n: Array[Vector3] = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := Vector3.ZERO
				s[a] = sg
				s[u] = k.x
				s[w] = k.y
				p.append(pt.call(s, a))
				n.append(nm.call(s))
			_quad(p, n, flat, o)
		if c <= 0.001:
			continue
		for su: float in [-1.0, 1.0]:
			for sw: float in [-1.0, 1.0]:  # chamfer strip along axis a, between faces u and w
				var s0 := Vector3.ZERO
				s0[a] = -1.0
				s0[u] = su
				s0[w] = sw
				var s1 := s0
				s1[a] = 1.0
				_quad([pt.call(s0, u), pt.call(s1, u), pt.call(s1, w), pt.call(s0, w)],
					[nm.call(s0), nm.call(s1), nm.call(s1), nm.call(s0)], wear, o)
	if c > 0.001:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					var s := Vector3(x, y, z)
					_tri([pt.call(s, 0), pt.call(s, 1), pt.call(s, 2)], [nm.call(s), nm.call(s), nm.call(s)], wear, o)
	return self

## Tube through points. radii may hold one value or one per point. closed caps.
func tube(pts: PackedVector3Array, radii: PackedFloat32Array, sides := 6) -> MeshKit:
	var rings: Array = []
	var col := Color(tint, 1.0)
	for k in pts.size():
		var d := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.y) > 0.9 else Vector3.UP).normalized()
		var y := x.cross(d)
		var ring: Array[Vector3] = []
		var nr: Array[Vector3] = []
		var r := radii[mini(k, radii.size() - 1)]
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			var n := x * cos(a) + y * sin(a)
			ring.append(pts[k] + n * r)
			nr.append(n)
		rings.append([ring, nr])
	for k in pts.size() - 1:
		var mid := (pts[k] + pts[k + 1]) / 2.0
		for s in sides:
			var t := (s + 1) % sides
			_quad([rings[k][0][s], rings[k][0][t], rings[k + 1][0][t], rings[k + 1][0][s]],
				[rings[k][1][s], rings[k][1][t], rings[k + 1][1][t], rings[k + 1][1][s]], col, mid)
	for e: int in [0, pts.size() - 1]:
		var inner := pts[1] if e == 0 else pts[e - 1]
		var ax := (pts[e] - inner).normalized()
		for s in range(1, sides - 1):
			var ids: Array[int] = [0, s, s + 1]
			var p: Array[Vector3] = []
			var n: Array[Vector3] = []
			for q in ids:
				p.append(rings[e][0][q])
				n.append((rings[e][1][q] + ax).normalized())
			_tri(p, n, col, inner)
	return self

func cyl(r: float, h: float, xf := Transform3D(), sides := 8, r_top := -1.0) -> MeshKit:
	var up := xf.basis.y.normalized() * h / 2.0
	return tube([xf.origin - up, xf.origin + up], [r, r if r_top < 0.0 else r_top], sides)

func ball(r: float, at := Vector3.ZERO, sides := 8, squash := Vector3.ONE, from := -1.0, to := 1.0) -> MeshKit:
	# from/to cut the ball by height (-1..1): from=0 gives a dome
	var rows := maxi(3, int(sides * 0.5 * (to - from) / 2.0) + 1)
	var g: Array = []
	var ng: Array = []
	for k in rows + 1:
		var y := lerpf(asin(from), asin(to), k / float(rows))
		var ring: Array[Vector3] = []
		var nr: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + 0.5) / sides
			var n := Vector3(cos(a) * cos(y), sin(y), sin(a) * cos(y))
			ring.append(at + n * r * squash)
			nr.append(n)
		g.append(ring)
		ng.append(nr)
	for k in rows:
		for s in sides:
			var t := (s + 1) % sides
			_quad([g[k][s], g[k][t], g[k + 1][t], g[k + 1][s]], [ng[k][s], ng[k][t], ng[k + 1][t], ng[k + 1][s]],
				Color(tint, 1.0), at)
	return self

## Flat piece seen from both sides, for leaves and cloth. half_a and half_b go from the middle to the edge
func strip(a: Vector3, b: Vector3, half_a: Vector3, half_b: Vector3) -> MeshKit:
	var up := (b - a).cross(half_a if half_a.length_squared() > half_b.length_squared() else half_b).normalized()
	var points: Array[Vector3] = [a - half_a, a + half_a, b + half_b, b - half_b]
	for side: float in [1.0, -1.0]:
		var normal := up * side
		_quad(points, [normal, normal, normal, normal], Color(tint, 1.0), (a + b) / 2.0 - normal)
	return self

## Umbrella: one closed cone of eight wedges with alternate colors, seen from both sides, and its hem
func parasol(top: Vector3, radius: float, height: float, color: Color, other: Color) -> MeshKit:
	for q in 8:
		var a := top + Vector3(cos(TAU * q / 8.0) * radius, -height, sin(TAU * q / 8.0) * radius)
		var b := top + Vector3(cos(TAU * (q + 1) / 8.0) * radius, -height, sin(TAU * (q + 1) / 8.0) * radius)
		var up := (b - top).cross(a - top).normalized()
		tint = color if q % 2 else other
		for side: float in [1.0, -1.0]:
			_tri([top, a, b], [up * side, up * side, up * side], Color(tint, 1.0), (top + a + b) / 3.0 - up * side)
		strip((a + b) / 2.0, (a + b) / 2.0 - Vector3(0, height * 0.22, 0), (b - a) / 2.0, (b - a) / 2.0)
	return self

## Hanging cable between two points with real sag
func cable(a: Vector3, b: Vector3, sag: float, r := 0.02, seg := 14) -> MeshKit:
	var p := PackedVector3Array()
	for k in seg + 1:
		var t := k / float(seg)
		var q := a.lerp(b, t)
		q.y -= sag * 4.0 * t * (1.0 - t)
		p.append(q)
	return tube(p, [r], 4)

## Three-legged antenna tower with sections of two colors
func lattice(base: Vector3, height: float, wide: float, narrow: float, color := Color("#E23A2E"), other := Color("#F2EEE6")) -> MeshKit:
	var sections := int(height / 0.62)
	for s in sections:
		var low: Array[Vector3] = []
		var high: Array[Vector3] = []
		for q in 3:
			var out := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * q / 3.0 + 0.52)
			low.append(base + out * lerpf(wide, narrow, s / float(sections)) + Vector3(0, height * s / sections, 0))
			high.append(base + out * lerpf(wide, narrow, (s + 1) / float(sections)) + Vector3(0, height * (s + 1) / sections, 0))
		use(color if int(s / 2) % 2 == 0 else other, PAINT)
		for q in 3:
			tube([low[q], high[q]], [wide * 0.082], 4)
			tube([low[q], high[(q + 1) % 3]], [wide * 0.038], 3)
			tube([high[q], high[(q + 1) % 3]], [wide * 0.038], 3)
	return self

func use(color: Color, surface := PAINT, metallic := 0.0) -> MeshKit:
	tint = color
	layer = surface
	metal = metallic
	return self

func append_mesh(m: Mesh, xf: Transform3D, color: Color, surface := PAINT) -> MeshKit:
	var ar := m.surface_get_arrays(0)
	var vv: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var ii: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	# every game primitive is convex: a normal from its centre always gives a closed outline shell
	var cc: Variant = ar[Mesh.ARRAY_COLOR]
	var b := _v.size()
	var nb := xf.basis.inverse().transposed()
	var bx := m.get_aabb()
	var ctr := bx.get_center()
	var hs := (bx.size * 0.5).max(Vector3.ONE * 0.001)
	for k in vv.size():
		_v.append(xf * vv[k])
		_n.append((nb * ((vv[k] - ctr) / hs)).normalized())
		_c.append(Color(color, cc[k].a if cc else 1.0))
		_u.append(Vector2(surface, 0.0))
	for k in ii:
		_i.append(b + k)
	return self

func mesh() -> ArrayMesh:
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = _v
	ar[Mesh.ARRAY_NORMAL] = _n
	ar[Mesh.ARRAY_COLOR] = _c
	ar[Mesh.ARRAY_TEX_UV2] = _u
	ar[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m

func node(tiles := 0.4) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	Surfaces.dress(mi, Color.WHITE, 0, 0.0, tiles)
	return mi

# --- cached primitives for ProceduralMesh -------------------------------------------------------------------------
static var _boxes := {}

static func bevel_box(size: Vector3) -> ArrayMesh:
	var k := size.snapped(Vector3.ONE * 0.001)
	if not _boxes.has(k):
		_boxes[k] = MeshKit.new().box(size).mesh()
	return _boxes[k]

## Faceted range. profile = heights sampled left to right; UV.y holds 0..1 height for the shader.
static func ridge(width: float, depth: float, profile: Callable, cols := 90, rows := 9, rough := 1.0, sd := 1) -> ArrayMesh:
	var f := FastNoiseLite.new()
	f.seed = sd
	f.frequency = 0.05
	f.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	f.fractal_octaves = 3
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var nn := PackedVector3Array()
	var top := 0.001
	for c in cols + 1:
		top = maxf(top, profile.call(c / float(cols)))
	for r in rows + 1:
		var k := r / float(rows)  # 0 = foot (near), 1 = crest
		for c in cols + 1:
			var t := c / float(cols)
			var hh: float = profile.call(t)
			var x := (t - 0.5) * width
			var e := pow(k, 1.25)
			var j := f.get_noise_2d(x * 1.3, k * 40.0) * rough
			v.append(Vector3(x + j * 1.2 * (1.0 - k), hh * e + j * hh * 0.10 * sin(PI * minf(k * 1.1, 1.0)) + (j * 0.35 if r == rows else 0.0), depth * (1.0 - k) + j * depth * 0.22 * (1.0 - k)))
			uv.append(Vector2(t, hh * e / top))
			nn.append(Vector3.BACK)
	for r in rows:
		for c in cols:
			var a := r * (cols + 1) + c
			var b := a + cols + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1] if (r + c) % 2 == 0 else [a, b, b + 1, a, b + 1, a + 1])
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_NORMAL] = nn
	ar[Mesh.ARRAY_TEX_UV] = uv
	ar[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	return m
