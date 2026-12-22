class_name TerrainBuilder
extends RefCounted
## Relevo que acompanha a pista: vale livre embaixo do deque, morros que sobem com a distância e uma
## cadeia de montanhas no horizonte. Também faz o mar de nuvens e a água (mesma grade).
## A grade é fina em volta do circuito e abre em progressão até ~3 km (uma malha, uma draw call).
## As linhas são calculadas em paralelo (WorkerThreadPool).

const SPLAT := 140.0            ## alcance do campo de distância até a pista (m)
const FAR := 3300.0

var world: Dictionary
var g: Dictionary
var kind := "void"
var sea := -INF                 ## nível da água (INF negativo = sem água)
var y_mid := 0.0
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var nx := 0
var nz := 0
var ix0 := 0                    ## início da parte fina da grade
var iz0 := 0
var mx := 0
var mz := 0
var cell := 12.0
var org := Vector2.ZERO
var dist := PackedFloat32Array()
var ty := PackedFloat32Array()
var rows: Array = []            ## [PackedFloat32Array] alturas por linha
var n_big: FastNoiseLite
var n_far: FastNoiseLite
var n_mask: FastNoiseLite
var n_crater: FastNoiseLite
var bounds := Rect2()


func active() -> bool:
	return kind != "void"


func build(track: TrackData, w: Dictionary, bnd: Rect2, root: Node3D, quality := "medium") -> void:
	world = w
	g = w.ground
	kind = String(g.kind)
	bounds = bnd
	var y0 := INF
	var y1 := -INF
	var d := 0.0
	while d < track.length:
		var p := track.curve.sample_baked(d)
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
		d += 12.0
	y_mid = (y0 + y1) * 0.5
	if kind == "void":
		return
	cell = 10.0 if quality == "high" else (13.0 if quality == "medium" else 18.0)
	if w.has("water"):
		sea = minf(y_mid + float(w.water.level), y0 - 7.0)
	_axes()
	_splat(track)
	var s := hash(track.id)
	n_big = _noise(s, float(g.freq), 5)
	n_far = _noise(s, float(g.freq), 2)
	n_mask = _noise(s + 7, float(g.freq) * 0.42, 2)
	if g.has("craters"):
		n_crater = FastNoiseLite.new()
		n_crater.seed = s + 11
		n_crater.noise_type = FastNoiseLite.TYPE_CELLULAR
		n_crater.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
		n_crater.cellular_jitter = 0.8
		n_crater.fractal_type = FastNoiseLite.FRACTAL_NONE
		n_crater.frequency = 0.013
	rows.resize(nz)
	var task := WorkerThreadPool.add_group_task(_row, nz, -1, true, "relevo")
	WorkerThreadPool.wait_for_group_task_completion(task)
	_ground_mesh(root)
	if sea > -INF:
		_water_mesh(root)


static func _noise(s: int, freq: float, oct: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = oct
	n.fractal_gain = 0.48
	return n


## Eixos: passo fixo dentro da região do circuito e crescente (×1,32) para fora.
func _axes() -> void:
	var pad := 220.0
	var a := bounds.position - Vector2(pad, pad)
	var sz := bounds.size + Vector2(pad, pad) * 2.0
	mx = int(ceil(sz.x / cell)) + 1
	mz = int(ceil(sz.y / cell)) + 1
	org = a
	var ext := PackedFloat32Array()
	var o := 0.0
	var st := cell
	while o < FAR:
		st *= 1.32
		o += st
		ext.append(o)
	ix0 = ext.size()
	iz0 = ext.size()
	for axis in 2:
		var arr := PackedFloat32Array()
		var start := a.x if axis == 0 else a.y
		var m := mx if axis == 0 else mz
		for i in range(ext.size() - 1, -1, -1):
			arr.append(start - ext[i])
		for i in m:
			arr.append(start + i * cell)
		for e in ext:
			arr.append(start + (m - 1) * cell + e)
		if axis == 0:
			xs = arr
		else:
			zs = arr
	nx = xs.size()
	nz = zs.size()


## Campo de distância até a pista (e a altura dela) na parte fina da grade.
func _splat(track: TrackData) -> void:
	dist.resize(mx * mz)
	dist.fill(SPLAT * SPLAT)
	ty.resize(mx * mz)
	ty.fill(y_mid)
	var r := int(ceil(SPLAT / cell))
	var d := 0.0
	while d < track.length:
		var p := track.curve.sample_baked(d)
		var ci := int((p.x - org.x) / cell)
		var cj := int((p.z - org.y) / cell)
		for j in range(maxi(0, cj - r), mini(mz, cj + r + 1)):
			var dz := org.y + j * cell - p.z
			var k := j * mx
			for i in range(maxi(0, ci - r), mini(mx, ci + r + 1)):
				var dx := org.x + i * cell - p.x
				var q := dx * dx + dz * dz
				if q < dist[k + i]:
					dist[k + i] = q
					ty[k + i] = p.y
		d += 9.0
	for i in dist.size():
		dist[i] = sqrt(dist[i])


func _row(j: int) -> void:
	var out := PackedFloat32Array()
	out.resize(nx)
	var z := zs[j]
	var jj := j - iz0
	var drop := float(g.drop)
	var near := float(g.near)
	var relief := float(g.relief)
	var ridged := float(g.ridged)
	var clouds := kind == "clouds"
	for i in nx:
		var x := xs[i]
		var ii := i - ix0
		var dd := SPLAT
		var base := y_mid
		if ii >= 0 and ii < mx and jj >= 0 and jj < mz:
			dd = dist[jj * mx + ii]
			base = lerpf(ty[jj * mx + ii], y_mid, smoothstep(60.0, SPLAT, dd))
		# quanto se está fora da região do circuito (cadeia de montanhas no horizonte)
		var ox := maxf(maxf(bounds.position.x - x, x - bounds.end.x), 0.0)
		var oz := maxf(maxf(bounds.position.y - z, z - bounds.end.y), 0.0)
		var o := sqrt(ox * ox + oz * oz)
		# longe a grade é larga: só as ondas grandes, senão os picos viram agulhas
		var n := lerpf(n_big.get_noise_2d(x, z), n_far.get_noise_2d(x, z), smoothstep(40.0, 420.0, o))
		var h := base - drop
		if clouds:
			var b := 1.0 - absf(n) * 2.0
			h += (b * 0.75 + n_mask.get_noise_2d(x, z) * 0.7) * relief * smoothstep(10.0, 90.0, dd) * (1.0 + smoothstep(100.0, 900.0, o) * 2.0)
		else:
			var rg := 1.0 - (sqrt(n * n + 0.010) - 0.045) * 2.2      # crista arredondada
			rg = maxf(rg, 0.0)
			rg *= rg
			var fb := n * 0.9 + 0.42
			var shape := lerpf(fb, rg, ridged)
			shape *= clampf(0.75 + n_mask.get_noise_2d(x, z) * 0.95, 0.15, 1.6)
			var amp := smoothstep(near * 0.45, SPLAT, dd) * 0.72 + smoothstep(120.0, 900.0, o) * 0.9
			if sea > -INF:
				# ilhas: só o que passa do limiar sai da água
				shape = (shape - 0.30) * 1.7
				h -= 2.0 * (1.0 - smoothstep(0.0, 40.0, dd))
			h += shape * relief * amp + n * 2.5
			if n_crater:
				# crateras: bacia com borda levantada
				var c := (n_crater.get_noise_2d(x, z) + 1.0) * 1.9
				h += (smoothstep(0.62, 0.9, c) * (1.0 - smoothstep(0.9, 1.5, c)) * 7.0 - (1.0 - smoothstep(0.1, 0.75, c)) * 9.0) * smoothstep(16.0, 60.0, dd)
			# nunca invade o vão da pista
			if dd < 34.0:
				h = minf(h, base - drop * 0.7)
		out[i] = h
	rows[j] = out


func _grid_arrays(ys: Callable, with_col: bool) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	v.resize(nx * nz)
	n.resize(nx * nz)
	for j in nz:
		var r: PackedFloat32Array = rows[j]
		var ra: PackedFloat32Array = rows[maxi(j - 1, 0)]
		var rb: PackedFloat32Array = rows[mini(j + 1, nz - 1)]
		var zspan := zs[mini(j + 1, nz - 1)] - zs[maxi(j - 1, 0)]
		var k := j * nx
		for i in nx:
			v[k + i] = Vector3(xs[i], r[i], zs[j])
			var a := maxi(i - 1, 0)
			var b := mini(i + 1, nx - 1)
			n[k + i] = Vector3(-(r[b] - r[a]) / (xs[b] - xs[a]), 1.0, -(rb[i] - ra[i]) / zspan).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	return arr


func _quads(skip: Callable = Callable()) -> PackedInt32Array:
	var idx := PackedInt32Array()
	idx.resize((nx - 1) * (nz - 1) * 6)
	var w := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			idx[w] = a
			idx[w + 1] = a + 1
			idx[w + 2] = a + nx
			idx[w + 3] = a + 1
			idx[w + 4] = a + nx + 1
			idx[w + 5] = a + nx
			w += 6
	return idx


func _ground_mesh(root: Node3D) -> void:
	var arr := _grid_arrays(Callable(), false)
	arr[Mesh.ARRAY_INDEX] = _quads()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/world_ground.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	var cs: Array = g.cols
	for k in 4:
		m.set_shader_parameter(["col_low", "col_mid", "col_high", "col_cliff"][k], Color(String(cs[k])))
	var clouds := kind == "clouds"
	var yl := y_mid - float(g.drop) - (float(g.relief) * 0.5 if clouds else 6.0)
	var yh := y_mid - float(g.drop) + float(g.relief) * (1.0 if clouds else 0.85)
	if sea > -INF:
		yl = sea
		yh = sea + float(g.relief) * 0.55
		if not world.water.has("mirror"):
			m.set_shader_parameter("sea_y", sea)
	m.set_shader_parameter("y_low", yl)
	m.set_shader_parameter("y_high", yh)
	m.set_shader_parameter("clouds", 1.0 if clouds else 0.0)
	for k in ["strata", "snow", "ripple"]:
		if g.has(k):
			m.set_shader_parameter(k, float(g[k]))
	if g.has("cracks"):
		m.set_shader_parameter("crack_col", Color(String(g.cracks[0])))
		m.set_shader_parameter("cracks", float(g.cracks[1]))
	if g.has("grid"):
		m.set_shader_parameter("grid_col", Color(String(g.grid[0])))
		m.set_shader_parameter("grid", float(g.grid[1]))
		m.set_shader_parameter("grid_size", float(g.grid[2]))
	_add(root, am, m, "Ground")


func _water_mesh(root: Node3D) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	v.resize(nx * nz)
	n.resize(nx * nz)
	c.resize(nx * nz)
	n.fill(Vector3.UP)
	for j in nz:
		var r: PackedFloat32Array = rows[j]
		for i in nx:
			v[j * nx + i] = Vector3(xs[i], sea, zs[j])
			c[j * nx + i] = Color(clampf(1.0 - (sea - r[i]) / 9.0, 0.0, 1.0), 0, 0)
	# só os quadros que têm água à vista
	var idx := PackedInt32Array()
	for j in nz - 1:
		var r0: PackedFloat32Array = rows[j]
		var r1: PackedFloat32Array = rows[j + 1]
		for i in nx - 1:
			if minf(minf(r0[i], r0[i + 1]), minf(r1[i], r1[i + 1])) > sea + 0.5:
				continue
			var a := j * nx + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]))
	if idx.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/world/world_water.gdshader")
	m.set_shader_parameter("noise_tex", load("res://assets/textures/world_noise.png"))
	m.set_shader_parameter("deep", Color(String(world.water.deep)))
	m.set_shader_parameter("shallow", Color(String(world.water.shallow)))
	m.set_shader_parameter("sky_col", Color(String(world.sky.mid)).lerp(Color(String(world.sky.hor)), 0.55))
	m.set_shader_parameter("spark_col", Color(String(world.light.col)))
	m.set_shader_parameter("mirror", float(world.water.get("mirror", 0.0)))
	_add(root, am, m, "Water")


func _add(root: Node3D, mesh: Mesh, mat: Material, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


# ───────────────────── consultas ─────────────────────

func _find(arr: PackedFloat32Array, v: float, i0: int, m: int) -> int:
	var k := int((v - arr[i0]) / cell)
	if k >= 0 and k < m - 1:
		return i0 + k
	return clampi(arr.bsearch(v, false) - 1, 0, arr.size() - 2)


## Altura do chão em (x, z).
func height(x: float, z: float) -> float:
	if kind == "void":
		return y_mid - 60.0
	var i := _find(xs, x, ix0, mx)
	var j := _find(zs, z, iz0, mz)
	var fx := clampf((x - xs[i]) / (xs[i + 1] - xs[i]), 0.0, 1.0)
	var fz := clampf((z - zs[j]) / (zs[j + 1] - zs[j]), 0.0, 1.0)
	var a: PackedFloat32Array = rows[j]
	var b: PackedFloat32Array = rows[j + 1]
	return lerpf(lerpf(a[i], a[i + 1], fx), lerpf(b[i], b[i + 1], fx), fz)


## Altura da superfície visível (chão ou água).
func surface(x: float, z: float) -> float:
	return maxf(height(x, z), sea)


## Inclinação (0 plano … ) aproximada em (x, z).
func slope(x: float, z: float) -> float:
	var e := 6.0
	return Vector2(height(x + e, z) - height(x - e, z), height(x, z + e) - height(x, z - e)).length() / (2.0 * e)
